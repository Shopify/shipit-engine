# frozen_string_literal: true

module Shipit
  class GitHubApp
    class Token
      class << self
        def from_github(github_response)
          new(github_response.token, github_response.expires_at)
        end
      end

      attr_reader :expires_at, :refresh_at

      def to_s
        @token
      end

      def initialize(token, expires_at)
        @token = token
        @expires_at = expires_at

        # This needs to be lower than the token's lifetime, but higher than the cache expiry setting.
        @refresh_at = expires_at - GITHUB_TOKEN_REFRESH_WINDOW
      end

      def blank?
        # Old tokens missing @refresh_at may be used upon deploy, so we should auto-correct for now.
        # TODO: Remove this assignment at a later date.
        @refresh_at ||= @expires_at - GITHUB_TOKEN_REFRESH_WINDOW
        @refresh_at.past?
      end
    end

    DOMAIN = 'github.com'
    AuthenticationFailed = Class.new(StandardError)
    API_STATUS_ID = 'brv1bkgrwx7q'

    GITHUB_EXPECTED_TOKEN_LIFETIME = 60.minutes
    GITHUB_TOKEN_RAILS_CACHE_LIFETIME = 50.minutes
    GITHUB_TOKEN_REFRESH_WINDOW = GITHUB_EXPECTED_TOKEN_LIFETIME - GITHUB_TOKEN_RAILS_CACHE_LIFETIME - 2.minutes

    class << self
      # Token providers by domain, for hosts that speak GitHub's REST API but do not issue
      # GitHub App installation tokens. A provider is called with the app and returns a
      # Token. Its token is cached like an installation token and sent as a bearer token.
      #
      #   Shipit::GitHubApp.register_token_provider('git.example.com') do |app|
      #     Shipit::GitHubApp::Token.new(fetch_token, expires_at)
      #   end
      def register_token_provider(domain, &provider)
        raise ArgumentError, 'A token provider needs a block' unless provider

        token_providers[domain.to_s.downcase] = provider
      end

      def token_providers
        @token_providers ||= {}
      end
    end

    attr_reader :oauth_teams, :domain, :bot_login

    def initialize(organization, config)
      super()
      @mutex = Mutex.new
      @organization = organization
      @config = (config || {}).with_indifferent_access
      @domain = @config[:domain] || DOMAIN
      @webhook_secret = @config[:webhook_secret].presence
      @bot_login = @config[:bot_login]

      oauth = (@config[:oauth] || {}).with_indifferent_access
      @oauth_id = oauth[:id]
      @oauth_secret = oauth[:secret]
      @oauth_teams = Array.wrap(oauth[:teams])
    end

    def login
      raise NotImplementedError, 'Handle App login / user'
    end

    def api
      # One client per domain: a client's endpoint is fixed when it is built, so a client
      # shared between apps on different domains would send requests to the wrong host.
      # Apps on the same domain share a client, and the token is set on each call.
      clients = (Thread.current[:github_clients] ||= {})
      credential = token_provider ? :bearer_token : :access_token
      client = (clients[domain] ||= new_client(credential => token))
      client.public_send("#{credential}=", token) if client.public_send(credential) != token
      client
    end

    def api_status
      conn = Faraday.new(url: 'https://www.githubstatus.com')
      response = conn.get('/api/v2/components.json')
      parsed = JSON.parse(response.body, symbolize_names: true)
      parsed[:components].find { |c| c[:id] == API_STATUS_ID }
    end

    def verify_webhook_signature(signature, message)
      return true unless webhook_secret

      algorithm, signature = signature.split("=", 2)
      return false unless algorithm == 'sha1'

      SecureCompare.secure_compare(signature, OpenSSL::HMAC.hexdigest(algorithm, webhook_secret, message))
    end

    def token_provider
      self.class.token_providers[domain.downcase]
    end

    def token
      unless token_provider
        return 't0kEn' if Rails.env.test? # TODO: figure out something cleaner
        return unless private_key && app_id && installation_id
      end

      @token = @token.presence || @mutex.synchronize { @token.presence || fetch_new_token }
      @token.to_s
    end

    def fetch_new_token
      # Rails can add 5 minutes to the cache entry expiration time when any TTL is provided,
      # so our TTL setting can be lower, and TTL + expires_in should be lower than the GitHub token expiration.
      Rails.cache.fetch(
        token_cache_key,
        expires_in: GITHUB_TOKEN_RAILS_CACHE_LIFETIME,
        race_condition_ttl: 4.minutes
      ) do
        token_provider ? fetch_token_from_provider : fetch_installation_token
      end
    end

    def oauth?
      oauth_id.present? && oauth_secret.present?
    end

    def oauth_config
      options = {}
      if enterprise?
        options = {
          site: api_endpoint,
          authorize_url: url('/login/oauth/authorize'),
          token_url: url('/login/oauth/access_token')
        }
      end

      [
        oauth_id,
        oauth_secret,
        { client_options: options }
      ]
    end

    def url(*path)
      @url ||= "https://#{domain}"
      path.empty? ? @url : File.join(@url, *path.map(&:to_s))
    end

    def api_endpoint
      url('/api/v3/') if enterprise?
    end

    def web_endpoint
      url if enterprise?
    end

    def enterprise?
      domain != DOMAIN
    end

    def new_client(options = {})
      if enterprise?
        options = options.reverse_merge(
          api_endpoint:,
          web_endpoint:
        )
      end
      client = Octokit::Client.new(options)
      client.middleware = faraday_stack
      client
    end

    private

    attr_reader :webhook_secret, :oauth_id, :oauth_secret

    # The key for github.com is unchanged so that existing cache entries stay valid.
    # Any other domain is part of the key, so the same organization name on two
    # domains never shares a token.
    def token_cache_key
      domain_key = enterprise? ? "#{domain}:" : ''
      organization_key = @organization.nil? ? '' : "#{@organization.downcase}:"
      "github:integration:#{domain_key}#{organization_key}access-token"
    end

    def fetch_installation_token
      response = new_client(bearer_token: authentication_payload).create_app_installation_access_token(
        installation_id
      )
      token = Token.from_github(response)
      raise AuthenticationFailed if token.blank?

      Rails.logger.info("Created GitHub access token ending #{token.to_s[-5..]}, expires at #{token.expires_at}"\
        " and will be refreshed at #{token&.refresh_at}")
      token
    end

    def fetch_token_from_provider
      token = token_provider.call(self)
      raise AuthenticationFailed, "The token provider for #{domain} returned no usable token" if token.blank?

      Rails.logger.info("Fetched a token for #{domain} from its token provider, expires at #{token.expires_at}"\
        " and will be refreshed at #{token.refresh_at}")
      token
    end

    def faraday_stack
      @faraday_stack ||= Faraday::RackBuilder.new do |builder|
        builder.use(
          Faraday::HttpCache,
          shared_cache: false,
          store: Rails.cache,
          logger: Rails.logger,
          serializer: NullSerializer
        )
        builder.use(GitHubHTTPCacheMiddleware)
        builder.use(Octokit::Response::RaiseError)
        builder.adapter(Faraday.default_adapter)
      end
    end

    def app_id
      @config.fetch(:app_id)
    end

    def installation_id
      @config.fetch(:installation_id)
    end

    def private_key
      @config.fetch(:private_key)
    end

    def authentication_payload
      payload = {
        iat: Time.now.to_i,
        exp: 10.minutes.from_now.to_i,
        iss: app_id
      }
      key = OpenSSL::PKey::RSA.new(private_key)
      JWT.encode(payload, key, 'RS256')
    end
  end
end

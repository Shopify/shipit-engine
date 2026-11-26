# Unreleased
* (bugfix) Offer the Kubernetes `restart` task only when the `kubernetes` section names both `namespace`
  and `context`. On stacks whose deploy and rollback steps come from elsewhere, a `kubernetes` section
  without them raised `KeyError` while the deploy spec was cached, so `CacheDeploySpecJob` failed and
  retried, and the stack kept its old cached deploy spec.
* (bugfix) Retry GitHub server errors in background jobs with polynomial backoff for ten attempts
  (about 4.3 hours plus jitter), retaining error reporting when retries are exhausted.

# 0.45.5
* (bugfix) Update existing check runs without first attempting a duplicate insert. Concurrent
  creations still update the existing run, and a savepoint keeps enclosing transactions usable.
* (bugfix) Scope status webhooks to their repository so commits with the same SHA in other
  repositories are not updated.

# 0.45.5
* Fix order of banners when global lock is enabled
* (bugfix) Widen `check_runs.details_url` and `check_runs.html_url` from 255 to 2048 characters. On MySQL, a
  check run with a longer `details_url` raised `ActiveRecord::ValueTooLong`, and `Shipit::Commit#refresh_check_runs!`
  stopped before it refreshed the remaining check runs of that commit. Install the new migration with
  `rake shipit:install:migrations db:migrate`.

# 0.45.4
* (performance) Preload commit statuses and check runs when serializing deploys. `DeploySerializer`
  embeds every commit of a deploy and `CommitSerializer` reads each commit's status, so rendering a
  deploy issued two queries per commit. On a deploy spanning thousands of commits that is thousands of
  round trips held open for the life of the request: in production `GET /api/stacks/:stack/tasks`
  responses reached 119s and pushed web processes into their memory limit. The commits relation now
  preloads, and both API index actions preload the task's user and commits.
* (bugfix) Fix task output flickering and freezing on long logs. Clusterize sized its virtual-scroll
  spacers with an inline style attribute produced by `outerHTML`, which a `style-src` Content
  Security Policy without `'unsafe-inline'` refuses to apply. The spacers collapsed to zero height,
  so the log viewport oscillated and stopped following new output. Heights are now applied via
  CSSOM after insertion.

# 0.45.3
* Retry CreateOnGithubJob on transient GitHub authentication failures.
* Stabilize PerformTaskJob tests by stubbing the task execution strategy instead of Command#stream!.

# 0.45.2
* (bugfix) Fix 404 error when removing all permissions from an API client

# 0.45.1
* Make `PRESENCE_CHECK_TIMEOUT` configurable via environment variable

# 0.45.0
* Shipit-engine now requires application to be at least on Rails 8.1.1.
* Remove dependency on SaasC that is lo longer maintained. A vanilla CSS file now ships  with shipit-engine.
  Users may see slightly different colors compared to before.

# 0.44.3
* Handle GithubOrganizationUnknown in GithubSyncJob by logging a warning and marking the stack as inaccessible.

* Update the bundler discovery section to let the `sed` command work with modern macs (issue #1371)
* Add config for `post` scripts on both deploy and rollback sections to run `on_error`
* Updated the code to allow for post scripts to run on command errors
* Added extra env config (FAILED/FAILURE_MESSAGE) for use in pre-/post-scripts
* Updated README to include `dependencies.bundler.frozen`
* Updated README to include sections on post scripts with on_error flag
* Refactored README to use mostly pure markdown instead of HTML

# 0.44.2
* Add dry-run flag for testing environments

# 0.44.1
* (bugfix) Fix NoMethodError in continuous delivery delayed banner when `next_commit_to_deploy` is nil

# 0.44.0
* Return 422 and log when a webhook is from an unknown (unconfigured) GitHub organization.

# 0.43.3
* (bugfix) Ensure we always call `bundle config set without`, even if the without group is empty

# 0.43.0
* Use `bundle config set frozen true` instead of deprecated `--frozen` flag

# 0.42.2
* Move git ask pass to env config for improved local development (##1441)

# 0.42.1

* Fix unbounded memory usage in RefreshCheckRunsJob(#1436)

# 0.42.0

* Allow explicit configuration of rollback variables (#1432)

# 0.41.1

* Fix commit statuses (#1424)

# 0.41.0

* Display banner with optional/default message when deployment checks are triggered (#1422)
* Retry GithubSyncJob when expected_head_sha is not found in the github response. (#1417)

# 0.40.1

* Suppress ActionView warnings (#1414)

# 0.40.0

* Allow `shipit.yml` inheritance. (#1393)
* Forward deploy custom env variable when rolling back.
* Pass `Shipit::Stack` to `DeploySpec::FileSystem.new` and make it accessible through an accessor. (#1356)
* Upgraded Rubocop to 1.48.0
* Upgraded to Rails 8.0
* Upgraded to Sqlite3 2.6.0
* Minimum Ruby version is now Ruby 3.2

# 0.39.0

* Minimum Ruby version is now Ruby 3.0
* Upgraded to Rails 7.1.1
* Upgraded Octokit to 5.6.1 (#1327)
* Migrate from legacy Rails secrets to credentials (#1326)
  * Rails secrets were [deprecated in Rails 7.1](https://github.com/rails/rails/pull/48472)
  * [Guide on credentials](https://guides.rubyonrails.org/security.html#custom-credentials)
* For deployments, `allow_concurrency` defaults to the same value as `force`. If wanted, it can be set separately by passing the intended value for `allow_concurrency` to `build_deploy` method

# 0.38.0

* Convert `commit_deployment_statuses.github_id` to bigint (#1312)
* Allow to lock and archive stacks from the API (#1282)
* Hide API tokens from the user interface after the initial creation (#1298)

# 0.37.0

* Suppress progress output for git checkout (#1278)
* Make API refresh action match non-API refresh action for stacks (#1277)

# 0.36.1

* Fix compatibility with Rails 7.0.3.1 (YAML serialized fields). (#1273)

# 0.36.0

* Allow to abort a task via the API. (#1240)
* Allow to update a Stack `environment` property from the API. (#1237)
* Increased `teams.slug` column from 50 to 255 characters. (#1233)
* Upgraded to Rails 7.0
* Minimum Ruby version is now Ruby 2.7
* Suppress git fetch progress output. (#1225)

# 0.35.1

* Fixup #1219: Suppress detached head advisory. (#1222)

# 0.35.0

* Suppress initial git clone progress output and detached head advisory. (#1219)
* Don't mark rollback tasks as faulty. (#1207)
* Bump Rails to 6.1.4.1. (#1216)
* Avoid reading the shipit.yml before the repo is fully cloned. (#1215)
* Properly pass the base env to git commands. (#1214)
* check_runs github_updated_at column defaults to nil instead of 0.
* Allow the deploy banner to stretch so that buttons do not get hidden. (#1208)
* Don't mark rollback task as faulty.

# 0.34.0

* Upgraded to Rails 6.1.
* Fixed Ruby 3.0 compatibility.
* The minimum required ruby version is now 2.6.
* Give precedence to configured `shell_paths` when executing commands. (#1186)
* Support for sending signed webhooks with the secret key. (#1150)
* No longer assume `master` is the default branch. (#1149)
* Support multiple GitHub organisations. (#1151)
* Allow changing the branch name through the API. (#1185)

# 0.33.0

* Use a Redis cache to store task output, instead of `output_chunks` (deprecate their use).
* Allow to replace the default task execution strategy (#1117).
* Clone repositories with `--recursive` to better handle repos with submodules (#1110).
* Added a `deploy.retries` and `rollback.retries` properties (#1109).
* Added review stacks, which allow to automatically create a stack when a pull request is opened,
  and to delete it when the pull request is closed. This allows to test branch on staging like
  environments (#1102).

# 0.32.0

* Optimize some queries (N+1).
* Added an API endpoint to update stacks.
* Added an API endpoint to trigger rollbacks.
* Added a power user endpoint `/<org>/<repo>` to list all stack of a repository.
* Fix the API response serialization for Ruby 2.6.6+ (#1092).
* Prevent gem released unless the `allowed_push_host` metadata is set in the gemspec (#1037).
* Added a new job `ReapDeadTasksJob` to support cleanup of jobs that are stuck in running, but report as dead.
  * This job runs every minute via the cron rake task.
  * When running this job for the first time, it may transition old zombie tasks, causing any side-effects to fire, like notifications.
* Limit the size of task output logs to 16 MB (#1041)

# 0.31.0

* Update omniauth-github to stop using a deprecated authentication method.
* Interpolate variables in the `links` section of the shipit.yml (#1018).

# 0.30.0

* Add a statistics page for stacks (#931).
* Permit archival of stacks (#969).
* Expose $DEPLOY_URL when running tasks (#981).
* Handle oversized commit messages (#996).
* Add the deployment_url in GitHub deployment records (#1010).
* Allow applications to register extra handlers for GitHub webhooks (#961).
* Display the configured application name in UI

# 0.29.0

* Upgraded to Rails 6.0.

# 0.28.1

* Fix a bug in GitHub API caching causing the cache to grow indefinitely (#935).
* Iterate over 25 rather than 10 commits to try to reconcile force pushed branches (#937).
* Better handle users with only private emails if the permission is available (#922).
* Fix GitHub API status fetching (#928).
* Fix last deployed branch name containing an extra `refs/` (#927).

# 0.28.0

* Fix default ordering of check runs causing retries to display an incorrect status.
* Include stack environment in page title.
* Fix handling of commits with an empty message (#872).

# 0.27.1

* Fix issue with CSRF protection being enabled on webhook and api controllers.

# 0.27.0

* Upgrade to Rails 5.2
* Fix a Postgres compatibility issue (#838).

# 0.26.0

* Record GitHub CheckRuns and display them like statuses.
* Optimize git operations to reduce lock contention.
* Fix kubernetes discovery module to not override user defined tasks.

# 0.25.1

* Improve GitHub API client management. Won't re-auth constantly if cache is disabled, and will keep the connection pool on re-auth.

# 0.25.0

* Stop storing outgoing webhooks in the database for efficiency reasons.
* Various thread safety fixes.
* Use a file lock rather than a redis lock for git locking.
* Handle orphan commits (no parents at all).
* Add a feature to push commit statuses on deploy success (experimental).
* Reject commits with missing statuses from the merge queue.
* Set `ROLLBACK=1` for rollback commands.
* Allow to disable authentication entirely with `SHIPIT_DISABLE_AUTH=1` for easier development.
* Don't pass OAuth scope to GitHub for the authentication process.

# 0.24.0

* Use HTTPS protocol for git operations.
* The default gem release method is now compatible with continuous delivery.
* The default gem release method now assume Shipit can push tags back to the origin repository.
* Set the proper origin remote on working directory repositories.

# 0.23.1

* Fix NoMethodError in CacheDeploySpecJob.

# 0.23.0

* Always fetch from the remote before a task to ensure any newly pushed tag is present.
* Release the browser extension endpoint.
* Add `title` property to tasks to control the task will be displayed in the timeline.
* Allow to configure the merge method used by the merge queue.
* Fix compatibility with GitHub Enterprise installations.

# 0.22.1

* Update omniauth Fix GitHub authentication for enterprise installations.
* Limit delete batches to 50 while purging deliveries to avoid excessive contention.

# 0.22.0

* Converted Shipit to use the new GitHub Apps API, older installations will have to redo their setup.

# 0.21.0

* Dropped MRI 2.2 support since it's EOL.
* The deprecated `Shipit.automatically_prepend_bundle_exec` option was removed.
* Revalidate merge request as soon as they are expired, and not when they could be merged again.
* Allow to configure Shipit to intepret some exit statuses as timeouts instead of regular failures.
* Distinguish deploy timeouts from deploy failures.
* Added blocking statuses. If they are missing or failing, they will prevent deploy even if they were reported on any of the commits in the deploy range.
* Fix shipit.yml updates not being taken into account for the `fetch` command.
* Fix failing membership webhooks for non fully downcase organization names.
* Fix status group links not being disabled when the status url is missing (https://github.com/Shopify/shipit-engine/issues/742).
* Use GitHub ID to refresh users via API to avoid login escaping issues.
* Improve hook deliveries purge mechanism to reduce database contention.
* Pull requests with pending CI will no longer be rejected immediately from the merge queue, they will remain on the queue until CI completes, or the PR needs revalidating.
* Added optional age limits to pull requests (in commit count and time) after which they will be rejected from the merge queue.

# 0.20.1

* Fix hook deliveries purge mechanism that wasn't deleting the correct records.

# 0.20.0

* Change hook deliveries history to only keep 500 for each hooks.
* Fix FetchDeployedRevisionJob failing for stacks with no git cache
* Fix caching of discovered tasks.
* Reconsider all undeployed commits for locking after a rollback has completed (https://github.com/Shopify/shipit-engine/issues/707).
* Marks deploys that are triggered while ignoring safety features (https://github.com/Shopify/shipit-engine/issues/699).
* Automatically prepending `bundle exec` to tasks is deprecated, set `Shipit.automatically_prepend_bundle_exec = false` to test the future behaviour before it is enforced.

# 0.19.0

* Fix MRI 2.4 support (https://github.com/attr-encrypted/attr_encrypted/issues/258)
* Add elementary fragment caching to speedup stacks#show
* Expose the `branch` field for stacks.
* Fix `index_tasks_by_stack_and_status`'s order.
* Index `commits` table by `(sha, stack_id)`.
* Index `pull_requests` table by `merge_status`.
* Fix Rails 5.1 compatibility issue when `active_record.belongs_to_required_by_default` is enabled.

# 0.18.1

* Handle environment hash with symbol keys.
* Fix a race condition allowing for duplicate deploys.

# 0.18.0

* Upgrade to Rails 5.1

# 0.17.0

* More explicit removal of dependent records when destroying a stack. Reduces total amount of calls to database and speed up removal.

* Automatically lock impacted commits when a revert is merged. This include the reverted commit as well as all its children up to the revert.

* Allow to lock undeployed commits, to prevent them from being deployed.

* Pull requests in the merge queue which are closed on Github will be marked as merged/cancelled as appropriate.

* TASK_ID environment variable is now available to tasks and deploy scripts.

# 0.16.0

* Move uncommon tasks to drop down menu.

* Add a CCMenu compatible API.

* Implement an optional merge queue, allowing to schedule pull requests to be merged as soon as the targeted branch is clear.

* Prevent `commit_status` and `deployable_status` hooks from firing if the commit is already deployed.

# 0.15.0

*   Add NPM package publishing support with either yarn or npm.

*   Add a `kubernetes` section in `shipit.yml` for first class k8s support (Still alpha).

*   Disregard GitHub's Cache-Control max-age directives, because they impose a 60 seconds resolution
    which is way too slow.

*   Bust caches from a delayed background job to avoid deadlocks on heavy traffic installations.

*   Properly delete statuses when a commit is destroyed.

*   Properly set default env on deploys triggered by continuous delivery.

*   Add `cron:purge_deliveries` task to only keep one month of hook delivery history.

*   Add `cron:hourly` task to call `cron:rollup`, `cron:refresh_users` and `cron:purge_deliveries` together.

# 0.14.0

*   Do not prepend `bundle exec` to custom tasks if `depedencies.override` is set.

    Otherwise there isn't any way to opt-out from automatic bundler discovery.

*   Command `variable` now allows a `select` to take a list of values, rather than a text field.

*   Fix stack header CSS when there is many custom tasks.

*   Handle GitHub repositories with no commits at all.

*   Add `deploy-to-gke` script, for deploying to Google Container Engine.

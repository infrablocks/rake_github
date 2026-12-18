# RakeGithub

Rake tasks for managing Github repositories.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'rake_github'
```

And then execute:

    $ bundle

Or install it yourself as:

    $ gem install rake_github

### System dependencies

The `secrets` task group encrypts secrets client-side using `rbnacl`, which
requires the native [libsodium](https://libsodium.org) library to be present on
the host. Install it before running any `secrets` task:

    # macOS
    $ brew install libsodium

    # Debian/Ubuntu
    $ apt-get install libsodium23

libsodium is only required when using the `secrets` tasks; the other task groups
have no additional system dependencies.

## Usage

### define_deploy_keys_tasks

### define_repository_tasks

Sets up rake tasks for managing deploy keys and merging pull requests.

```ruby
require 'rake_github'

RakeGithub.define_repository_tasks(
  namespace: :github,
  repository: 'org/repo', # required
) do |t|
  t.access_token = "your_github_access_token" # required
  t.deploy_keys = [
    {
      title: 'Deploy Key',
      public_key: File.read('path/to/your_deploy_key.public')
    }
  ]
end
```

| Parameter                       | Type   | Required | Description                                                | Example                                                | Default                              |
|---------------------------------|--------|----------|------------------------------------------------------------|--------------------------------------------------------|--------------------------------------|
| repository                      | string | Y        | Repository to perform tasks upon                           | 'organisation/repository_name'                         | N/A                                  |
| access_token                    | string | Y        | Github token for authorisation                             | 'ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'            | N/A                                  |
| deploy_keys                     | array  | N        | Keys to deploy to repository                               | { title: string, public_key: string, read_only: bool } | [ ]                                  |
| deploy_keys_namespace           | symbol | N        | Namespace to contain deploy keys tasks                     | :deploy_tasks                                          | :deploy_keys                         |
| deploy_keys_destroy_task_name   | symbol | N        | Option to change the destroy task name                     | :obliterate                                            | :destroy                             |
| deploy_keys_provision_task_name | symbol | N        | Option to change the provision task name                   | :add                                                   | :provision                           |
| deploy_keys_ensure_task_name    | symbol | N        | Option to change the ensure task name                      | :destroy_and_provision                                 | :ensure                              |
| secrets                         | array  | N        | Secrets to provision on the repository                     | { name: string, value: string, dependabot: bool }     | [ ]                                  |
| secrets_namespace               | symbol | N        | Namespace to contain secrets tasks                         | :repository_secrets                                    | :secrets                             |
| secrets_destroy_task_name       | symbol | N        | Option to change the secrets destroy task name             | :obliterate                                            | :destroy                             |
| secrets_provision_task_name     | symbol | N        | Option to change the secrets provision task name           | :add                                                   | :provision                           |
| secrets_ensure_task_name        | symbol | N        | Option to change the secrets ensure task name              | :destroy_and_provision                                 | :ensure                              |
| environments                    | array  | N        | Environments to provision on the repository                | { name: string, reviewers: array }                     | [ ]                                  |
| environments_namespace          | symbol | N        | Namespace to contain environments tasks                    | :repository_environments                               | :environments                        |
| environments_destroy_task_name  | symbol | N        | Option to change the environments destroy task name        | :obliterate                                            | :destroy                             |
| environments_provision_task_name| symbol | N        | Option to change the environments provision task name      | :add                                                   | :provision                           |
| environments_ensure_task_name   | symbol | N        | Option to change the environments ensure task name         | :destroy_and_provision                                 | :ensure                              |
| namespace                       | symbol | N        | Namespace for tasks to live in, defaults to root namespace | :rake_github                                           | N/A                                  |

Exposes tasks:

```shell
$ rake -T

rake github:deploy_keys:destroy
rake github:deploy_keys:ensure
rake github:deploy_keys:provision
rake github:secrets:destroy
rake github:secrets:ensure
rake github:secrets:provision
rake github:environments:destroy
rake github:environments:ensure
rake github:environments:provision
rake github:pull_requests:merge[branch_name,commit_message]
```

#### deploy_keys:provision

Provisions deploy keys to the specified repository.

#### deploy_keys:destroy

Destroys deploy keys from the specified repository.

#### deploy_keys:ensure

Destroys and then provisions deploy keys on the specified repository.

#### pull_requests:merge[branch_name,commit_message]

Merges the PR associated with the `branch_name`. Branch name is required.

`commit_message` is optional, and can contain the original commit message with
the `%s` placeholder, e.g. `pull_requests:merge[new_feature,"%s [skip ci]"]`.

### define_secrets_tasks

Sets up rake tasks for managing repository secrets. Each secret is written to
the Actions secret store by default. A secret can additionally be written to the
Dependabot secret store by setting `dependabot: true`, so that
Dependabot-triggered workflow runs can read the secrets they need. Secrets are
encrypted client-side before being sent to GitHub.

These tasks require the native libsodium library to be installed on the host —
see [System dependencies](#system-dependencies) above.

```ruby
require 'rake_github'

RakeGithub.define_secrets_tasks(
  namespace: :secrets,
  repository: 'org/repo', # required
) do |t|
  t.access_token = "your_github_access_token" # required
  t.secrets = [
    {
      name: 'SOME_SECRET',
      value: 'some-plaintext-value'
    },
    {
      name: 'SHARED_SECRET',
      value: 'another-plaintext-value',
      dependabot: true # also write to the Dependabot store
    }
  ]
end
```

| Parameter            | Type   | Required | Description                                                | Example                                     | Default    |
|----------------------|--------|----------|------------------------------------------------------------|---------------------------------------------|------------|
| repository           | string | Y        | Repository to perform tasks upon                           | 'organisation/repository_name'              | N/A        |
| access_token         | string | Y        | Github token for authorisation                             | 'ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' | N/A        |
| secrets              | array  | N        | Secrets to provision on the repository                     | { name: string, value: string, dependabot: bool } | [ ]        |
| destroy_task_name    | symbol | N        | Option to change the destroy task name                     | :obliterate                                 | :destroy   |
| provision_task_name  | symbol | N        | Option to change the provision task name                   | :add                                        | :provision |
| ensure_task_name     | symbol | N        | Option to change the ensure task name                      | :destroy_and_provision                      | :ensure    |
| namespace            | symbol | N        | Namespace for tasks to live in, defaults to root namespace | :secrets                                    | N/A        |

Exposes tasks:

```shell
$ rake -T

rake secrets:destroy
rake secrets:ensure
rake secrets:provision
```

#### secrets:provision

Provisions the specified secrets to the repository, writing each one to the
Actions secret store and, for secrets marked `dependabot: true`, also to the
Dependabot secret store.

#### secrets:destroy

Destroys the specified secrets from the repository, removing each one from both
the Actions and Dependabot secret stores.

#### secrets:ensure

Destroys and then provisions the specified secrets on the repository.

### define_environments_tasks

Sets up rake tasks for managing GitHub deployment environments, including
protection rules such as required reviewers. Team and user reviewers are
resolved to their numeric ids before being sent to GitHub.

```ruby
require 'rake_github'

RakeGithub.define_environments_tasks(
  namespace: :environments,
  repository: 'org/repo', # required
) do |t|
  t.access_token = "your_github_access_token" # required
  t.environments = [
    {
      name: 'release',
      wait_timer: 0,
      prevent_self_review: false,
      reviewers: [
        { team: 'maintainers' },
        { user: 'someone' }
      ],
      deployment_branch_policy: {
        protected_branches: true,
        custom_branch_policies: false
      }
    }
  ]
end
```

Only `name` is required for each environment; every other key is optional and
is omitted from the GitHub API payload when absent.

| Parameter            | Type   | Required | Description                                                | Example                                     | Default        |
|----------------------|--------|----------|------------------------------------------------------------|---------------------------------------------|----------------|
| repository           | string | Y        | Repository to perform tasks upon                           | 'organisation/repository_name'              | N/A            |
| access_token         | string | Y        | Github token for authorisation                             | 'ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx' | N/A            |
| environments         | array  | N        | Environments to provision on the repository                | { name: string, reviewers: array }          | [ ]            |
| destroy_task_name    | symbol | N        | Option to change the destroy task name                     | :obliterate                                 | :destroy       |
| provision_task_name  | symbol | N        | Option to change the provision task name                   | :add                                        | :provision     |
| ensure_task_name     | symbol | N        | Option to change the ensure task name                      | :destroy_and_provision                      | :ensure        |
| namespace            | symbol | N        | Namespace for tasks to live in, defaults to root namespace | :environments                               | N/A            |

Exposes tasks:

```shell
$ rake -T

rake environments:destroy
rake environments:ensure
rake environments:provision
```

#### environments:provision

Provisions the specified environments on the repository, resolving any team
and user reviewers to their numeric ids.

#### environments:destroy

Destroys the specified environments from the repository. This is irreversible
and also discards each environment's protection rules, environment secrets and
deployment history. `environments:ensure` therefore fully recreates each
environment rather than patching it in place.

#### environments:ensure

Destroys and then provisions the specified environments on the repository.

### define_workflows_tasks

Defines `workflows:lint`, which checks the GitHub Actions workflows and the
Dependabot configuration of a repository against the InfraBlocks CI standard,
and the `workflows:arbitre:*` tasks which fetch the linter it uses.

```ruby
RakeGithub.define_workflows_tasks(namespace: :github)

task check: %i[rubocop github:workflows:lint]
```

That is all a repository needs. There is nothing to configure and nothing to
install: the task fetches the pinned version of
[arbitre](https://github.com/jdx/arbitre) into the cache of the user
(`$XDG_CACHE_HOME/rake_github/arbitre/<version>`, `~/.cache` by default), so
the repository has nothing to ignore either.

The task supports the following optional parameters:

| Name        | Description                                     | Default                    |
|-------------|-------------------------------------------------|----------------------------|
| `namespace` | The namespace to nest `workflows` in            | none                       |
| `directory` | The repository to lint                          | `.`                        |
| `version`   | The version of arbitre to fetch                 | the version the gem pins   |
| `path`      | Where to keep arbitre                           | the cache of the user      |

#### workflows:lint

Runs two checks and fails if either reports anything:

1. arbitre, with the configuration this gem ships in
   `lib/rake_github/workflows/arbitre.yaml`. The configuration is passed on the
   command line, so a `.github/arbitre.yaml` in the repository is not read and
   a repository cannot relax a rule. It enforces, among others: third-party
   actions pinned to a commit SHA with a version comment, only
   `actions/checkout` and `infrablocks/github-actions/asdf_install` as actions,
   `timeout-minutes` on every job, least-privilege `permissions`,
   `persist-credentials: false` on checkout, no event data inside `run:`, only
   the agreed secrets, a Dependabot cooldown of 7 days, scripts of at most 3
   lines and no `continue-on-error`.
2. The structure of the workflows, which arbitre cannot express, asserted from
   `arbitre --export-facts`:

   | Rule                   | Asserts                                                                                                   |
   |------------------------|-----------------------------------------------------------------------------------------------------------|
   | `workflow-files`       | `.github/workflows` holds `pr.yaml` and `main.yaml` and nothing else                                      |
   | `workflow-name`        | they are named `Pull Request` and `Main`                                                                  |
   | `workflow-triggers`    | `pr.yaml` runs on `pull_request` only, `main.yaml` on pushes to `main` only                               |
   | `workflow-concurrency` | no concurrency group for a whole workflow                                                                 |
   | `job-names`            | jobs are `check`, `test`, `build`, `prerelease`, `release` and, in `pr.yaml`, `merge-pull-request`         |
   | `job-needs`            | `prerelease` needs every check job, `release` needs `prerelease`                                          |
   | `job-runner`           | every job runs on `ubuntu-latest`                                                                         |
   | `job-concurrency`      | a queueing group sets `queue: max`; in `main.yaml` no group cancels, and `prerelease` and `release` each have their own |
   | `action-major-tag`     | `actions/*` and `infrablocks/*` actions are pinned to a major tag such as `v4`                            |

Where the standard allows an exception, the workflow says so on the line above:

```yaml
- name: Notify Slack
  if: ${{ !cancelled() }}
  # arbitre ignore=continue-on-error
  continue-on-error: true
  run: ./go "slack:notify[${{ job.status }}]"
```

A job which pushes sets `persist-credentials: true` on its checkout, and a
repository which cannot avoid a registry key marks where it reads it with
`# arbitre ignore=undefined-property`.

### define_release_task

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run
`rake spec` to run the tests. You can also run `bin/console` for an interactive
prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To
release a new version, update the version number in `version.rb`, and then run
`bundle exec rake release`, which will create a git tag for the version, push
git commits and tags, and push the `.gem` file to
[rubygems.org](https://rubygems.org).

### Managing CI keys

To encrypt a GPG key for use by CI:

```bash
openssl aes-256-cbc \
  -e \
  -md sha1 \
  -in ./config/secrets/ci/gpg.private \
  -out ./.github/gpg.private.enc \
  -k "<passphrase>"
```

To check decryption is working correctly:

```bash
openssl aes-256-cbc \
  -d \
  -md sha1 \
  -in ./.github/gpg.private.enc \
  -k "<passphrase>"
```

## Contributing

Bug reports and pull requests are welcome on GitHub at
https://github.com/infrablocks/rake_github. This project is intended to be a
safe, welcoming space for collaboration, and contributors are expected to adhere
to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.

## License

The gem is available as open source under the terms of the
[MIT License](http://opensource.org/licenses/MIT).

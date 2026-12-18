# frozen_string_literal: true

require 'rake_github/exceptions'
require 'rake_github/version'
require 'rake_github/tasks'
require 'rake_github/task_sets'
require 'rake_github/workflows'

module RakeGithub
  def self.define_deploy_keys_tasks(opts = {}, &)
    RakeGithub::TaskSets::DeployKeys.define(opts, &)
  end

  def self.define_secrets_tasks(opts = {}, &)
    RakeGithub::TaskSets::Secrets.define(opts, &)
  end

  def self.define_environments_tasks(opts = {}, &)
    RakeGithub::TaskSets::Environments.define(opts, &)
  end

  def self.define_repository_tasks(opts = {}, &)
    RakeGithub::TaskSets::Repository.define(opts, &)
  end

  def self.define_workflows_tasks(opts = {})
    RakeGithub::TaskSets::Workflows.define(opts)
  end

  def self.define_release_task(opts = {}, &)
    RakeGithub::Tasks::Releases::Create.define(opts, &)
  end
end

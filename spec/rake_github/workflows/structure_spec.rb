# frozen_string_literal: true

require 'spec_helper'

describe RakeGithub::Workflows::Structure do
  include WorkflowFacts

  def findings_for(*workflows)
    described_class.new(facts(*workflows)).findings
  end

  def messages_for(*workflows)
    findings_for(*workflows).map(&:message)
  end

  it 'reports nothing for workflows which follow the standard' do
    expect(findings_for(pr_workflow, main_workflow)).to(eq([]))
  end

  describe 'workflow files' do
    it 'reports a missing pr.yaml' do
      expect(messages_for(main_workflow))
        .to(eq(['workflow ".github/workflows/pr.yaml" is missing']))
    end

    it 'reports a missing main.yaml' do
      expect(messages_for(pr_workflow))
        .to(eq(['workflow ".github/workflows/main.yaml" is missing']))
    end

    it 'reports a workflow file other than pr.yaml and main.yaml' do
      extra = workflow('release.yml', 'Release', [event('push')], [])

      findings = findings_for(pr_workflow, main_workflow, extra)

      expect(findings.map(&:to_s))
        .to(eq(['.github/workflows/release.yml:1:1: only "pr.yaml" and ' \
                '"main.yaml" are allowed in ".github/workflows" ' \
                '[workflow-files]']))
    end
  end

  describe 'workflow names' do
    it 'reports a pr.yaml which is not named "Pull Request"' do
      pr = pr_workflow.merge(
        'name' => { 'value' => 'PR', 'location' => WorkflowFacts::LOCATION }
      )

      expect(messages_for(pr, main_workflow))
        .to(eq(['workflow must be named "Pull Request", not "PR"']))
    end

    it 'reports a main.yaml without a name' do
      main = main_workflow.except('name')

      expect(messages_for(pr_workflow, main))
        .to(eq(['workflow must be named "Main"']))
    end
  end

  describe 'workflow triggers' do
    it 'reports workflow_dispatch' do
      main = main_workflow.merge(
        'events' => [event('push', 'branches' => ['main']),
                     event('workflow_dispatch')]
      )

      expect(messages_for(pr_workflow, main))
        .to(eq(['trigger "workflow_dispatch" is not allowed: main.yaml ' \
                'runs on "push" only']))
    end

    it 'reports a pr.yaml which does not run on pull_request' do
      pr = pr_workflow.merge('events' => [event('pull_request_target')])

      expect(messages_for(pr, main_workflow))
        .to(eq(['trigger "pull_request_target" is not allowed: pr.yaml ' \
                'runs on "pull_request" only',
                'pr.yaml must run on "pull_request"']))
    end

    it 'reports a main.yaml which runs on pushes to other branches' do
      main = main_workflow.merge(
        'events' => [event('push', 'branches' => %w[main develop])]
      )

      expect(messages_for(pr_workflow, main))
        .to(eq(['main.yaml must run on pushes to "main" only']))
    end

    it 'reports a main.yaml which runs on every push' do
      main = main_workflow.merge('events' => [event('push')])

      expect(messages_for(pr_workflow, main))
        .to(eq(['main.yaml must run on pushes to "main" only']))
    end
  end

  describe 'job names' do
    it 'allows every job of the fixed set' do
      jobs = [job('check'), job('test'), job('build'),
              job('prerelease', 'needs' => %w[check test build]),
              job('release', 'needs' => ['prerelease'])]
      pr = pr_workflow([*jobs, job('merge-pull-request')])

      expect(findings_for(pr, main_workflow)).to(eq([]))
    end

    it 'reports a job outside the fixed set' do
      pr = pr_workflow([job('check'), job('lint')])

      expect(messages_for(pr, main_workflow))
        .to(eq(['job "lint" is not allowed: jobs are "check", "test", ' \
                '"build", "prerelease", "release" and, in pr.yaml only, ' \
                '"merge-pull-request"']))
    end

    it 'reports merge-pull-request in main.yaml' do
      main = main_workflow([job('check'), job('merge-pull-request')])

      expect(findings_for(pr_workflow, main).map(&:rule))
        .to(eq(['job-names']))
    end
  end

  describe 'job wiring' do
    it 'reports a prerelease which does not need every check job' do
      pr = pr_workflow(
        [job('check'), job('test'),
         job('prerelease', 'needs' => ['check'])]
      )

      expect(messages_for(pr, main_workflow))
        .to(eq(['job "prerelease" must need "test"']))
    end

    it 'reports a release which does not need prerelease' do
      pr = pr_workflow(
        [job('check'),
         job('prerelease', 'needs' => ['check']),
         job('release', 'needs' => ['check'])]
      )

      expect(messages_for(pr, main_workflow))
        .to(eq(['job "release" must need "prerelease"']))
    end
  end

  describe 'runners' do
    it 'reports a job which does not run on ubuntu-latest' do
      pr = pr_workflow([job('check', 'runs_on' => %w[self-hosted linux])])

      expect(messages_for(pr, main_workflow))
        .to(eq(['job "check" must run on "ubuntu-latest", not ' \
                '"self-hosted, linux"']))
    end
  end

  describe 'concurrency' do
    it 'reports concurrency at workflow level' do
      pr = pr_workflow(
        [job('check')],
        'concurrency' => concurrency('pr', cancel_in_progress: true)
      )

      findings = findings_for(pr, main_workflow)

      expect(findings.map(&:to_s))
        .to(eq(['.github/workflows/pr.yaml:7:5: concurrency must be set ' \
                'per job, never for the whole workflow: a cancelling ' \
                'group would cancel a job which publishes or creates ' \
                'cloud resources [workflow-concurrency]']))
    end

    it 'allows a cancelling group on a job of pr.yaml' do
      pr = pr_workflow(
        [job('check',
             'concurrency' => concurrency('pr', cancel_in_progress: true))]
      )

      expect(findings_for(pr, main_workflow)).to(eq([]))
    end

    it 'reports a cancelling group on a job of main.yaml' do
      main = main_workflow(
        [job('check',
             'concurrency' => concurrency('main', cancel_in_progress: true))]
      )

      expect(messages_for(pr_workflow, main))
        .to(eq(['concurrency of job "check" must set ' \
                '"cancel-in-progress: false" and "queue: max": no run of ' \
                'main.yaml is cancelled or skipped']))
    end

    it 'reports a queueing group without queue: max' do
      pr = pr_workflow(
        [job('test',
             'concurrency' => concurrency('aws', cancel_in_progress: false))]
      )

      expect(messages_for(pr, main_workflow))
        .to(eq(['concurrency of job "test" must set "queue: max": ' \
                'without it a waiting run is replaced by a newer one']))
    end

    it 'reports prerelease and release of main.yaml without a group' do
      main = main_workflow(
        [job('check'),
         job('prerelease', 'needs' => ['check']),
         job('release', 'needs' => ['prerelease'])]
      )

      expect(messages_for(pr_workflow, main))
        .to(eq(['job "prerelease" must set a concurrency group',
                'job "release" must set a concurrency group']))
    end

    it 'reports prerelease and release sharing a group' do
      group = concurrency('main', cancel_in_progress: false, queue: 'max')
      main = main_workflow(
        [job('check'),
         job('prerelease', 'needs' => ['check'], 'concurrency' => group),
         job('release', 'needs' => ['prerelease'], 'concurrency' => group)]
      )

      expect(messages_for(pr_workflow, main))
        .to(eq(['jobs "prerelease" and "release" must not share the ' \
                'concurrency group "main": a release waiting for ' \
                'approval would block later merges']))
    end
  end

  describe 'action pins' do
    it 'allows actions/* and infrablocks/* at a major tag' do
      pr = pr_workflow(
        [job('check', 'steps' => [
               action_step('actions/checkout@v4', 'semver-tag'),
               action_step('infrablocks/github-actions/asdf_install@v1',
                           'semver-tag')
             ])]
      )

      expect(findings_for(pr, main_workflow)).to(eq([]))
    end

    it 'reports actions/* at a branch' do
      pr = pr_workflow(
        [job('check', 'steps' => [
               action_step('actions/checkout@main', 'other-tag-or-branch')
             ])]
      )

      expect(findings_for(pr, main_workflow).map(&:to_s))
        .to(eq(['.github/workflows/pr.yaml:9:9: action ' \
                '"actions/checkout@main" must be pinned to a major tag ' \
                'like "v4" [action-major-tag]']))
    end

    it 'reports infrablocks/* at a minor tag' do
      pr = pr_workflow(
        [job('check', 'steps' => [
               action_step('infrablocks/github-actions/asdf_install@v1.2',
                           'semver-tag')
             ])]
      )

      expect(findings_for(pr, main_workflow).map(&:rule))
        .to(eq(['action-major-tag']))
    end

    it 'leaves the pins of other owners to arbitre' do
      pr = pr_workflow(
        [job('check', 'steps' => [
               action_step('ruby/setup-ruby@v1', 'semver-tag')
             ])]
      )

      expect(findings_for(pr, main_workflow)).to(eq([]))
    end
  end

  it 'reports a workflow which could not be parsed' do
    main = { 'path' => '.github/workflows/main.yaml', 'parsed' => false }

    expect(messages_for(pr_workflow, main))
      .to(eq(['workflow could not be parsed, so its structure was not ' \
              'checked']))
  end
end

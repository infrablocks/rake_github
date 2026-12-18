# frozen_string_literal: true

require 'spec_helper'

describe RakeGithub::Tasks::Workflows::Lint do
  include_context 'rake'
  include WorkflowFacts

  let(:directory) { File.realpath(Dir.mktmpdir) }

  after { FileUtils.rm_rf(directory) }

  def define_task(opts = {}, &block)
    namespace :workflows do
      described_class.define(opts, &block)
    end
  end

  def fake_arbitre(**)
    FakeArbitre.new(
      directory, facts: facts(pr_workflow, main_workflow), **
    )
  end

  def lint_with(arbitre, opts = {})
    define_task({ binary: arbitre.binary, directory: directory,
                  prerequisites: [] }.merge(opts))

    Rake::Task['workflows:lint'].invoke
  end

  it 'adds a lint task in the namespace in which it is created' do
    define_task

    expect(Rake.application).to(have_task_defined('workflows:lint'))
  end

  it 'gives the lint task a description' do
    define_task

    expect(Rake::Task['workflows:lint'].full_comment)
      .to(eq('Lint the GitHub Actions workflows and Dependabot ' \
             'configuration against the CI standard'))
  end

  it 'ensures arbitre is present first' do
    define_task

    expect(Rake::Task['workflows:lint'].prerequisites)
      .to(eq(['arbitre:ensure']))
  end

  it 'fails if no binary is provided' do
    define_task(prerequisites: [])

    expect { Rake::Task['workflows:lint'].invoke }
      .to(raise_error(RakeFactory::RequiredParameterUnset))
  end

  it 'lints the directory with the configuration of the gem' do
    arbitre = fake_arbitre(quiet: true)

    lint_with(arbitre)

    expect(arbitre.calls.first)
      .to(eq('directory' => directory,
             'args' => ['--config-file', RakeGithub::Workflows::CONFIGURATION,
                        '--strict-exit', '--no-baseline', '--no-online']))
  end

  it 'ships its configuration' do
    expect(File.file?(RakeGithub::Workflows::CONFIGURATION)).to(be(true))
  end

  it 'passes when arbitre and the structure report nothing' do
    expect { lint_with(fake_arbitre) }
      .to(output(/arbitre findings/).to_stdout_from_any_process)
  end

  it 'fails when arbitre reports findings' do
    arbitre = fake_arbitre(lint_status: 1)

    expect { lint_with(arbitre) }
      .to(raise_error(RakeGithub::Exceptions::WorkflowLintFailed,
                      'workflows do not follow the CI standard')
            .and(output.to_stdout_from_any_process))
  end

  it 'reports the structure even when arbitre reports findings' do
    arbitre = FakeArbitre.new(
      directory, facts: facts(pr_workflow), lint_status: 1
    )

    expect { lint_with(arbitre) }
      .to(raise_error(RakeGithub::Exceptions::WorkflowLintFailed)
            .and(output(
              %r{\.github/workflows/main\.yaml:1:1: workflow .* is missing}
            ).to_stdout_from_any_process))
  end

  it 'fails when the structure does not follow the standard' do
    arbitre = FakeArbitre.new(directory, facts: facts(pr_workflow))

    expect { lint_with(arbitre) }
      .to(raise_error(RakeGithub::Exceptions::WorkflowLintFailed)
            .and(output.to_stdout_from_any_process))
  end

  it 'fails when arbitre cannot export the facts' do
    arbitre = fake_arbitre(facts_status: 3)

    expect { lint_with(arbitre) }
      .to(raise_error(RakeGithub::Exceptions::WorkflowLintFailed,
                      'arbitre could not export the facts of the workflows')
            .and(output.to_stdout_from_any_process))
  end
end

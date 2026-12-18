# frozen_string_literal: true

require 'spec_helper'

# Runs the real arbitre, which the task fetches, so that the configuration
# the gem ships is proven against the version the gem pins.
describe RakeGithub, '.define_workflows_tasks' do
  include_context 'rake'

  def lint(fixture)
    Dir.mktmpdir do |directory|
      FileUtils.cp_r("spec/fixtures/workflows/#{fixture}/.", directory)
      # arbitre looks for the root of a Git repository
      FileUtils.mkdir(File.join(directory, '.git'))
      described_class.define_workflows_tasks(directory:)

      Rake::Task['workflows:lint'].invoke
    end
  end

  def rules_reported_for(fixture)
    output = StringIO.new
    begin
      lint_capturing(fixture, output)
    rescue RakeGithub::Exceptions::WorkflowLintFailed
      # expected: the rules reported are what is asserted
    end
    output.string.scan(/\[([a-z-]+)\]$/).flatten.uniq.sort
  end

  def lint_capturing(fixture, output)
    reader, writer = IO.pipe
    stdout = $stdout.dup
    $stdout.reopen(writer)
    lint(fixture)
  ensure
    $stdout.reopen(stdout)
    writer.close
    output.write(reader.read)
  end

  it 'passes workflows which follow the standard' do
    expect { lint('standard') }.not_to(raise_error)
  end

  it 'fails workflows which do not follow the standard' do
    expect { lint('non_standard') }
      .to(raise_error(RakeGithub::Exceptions::WorkflowLintFailed)
            .and(output.to_stdout_from_any_process))
  end

  it 'reports every rule the non-standard workflows break' do
    expect(rules_reported_for('non_standard'))
      .to(eq(%w[
               action-major-tag artipacked concurrency-cancels-prs
               concurrency-cancels-release continue-on-error dangerous-triggers
               excessive-permissions forbidden-uses job-concurrency job-names
               job-runner max-run-lines missing-timeout missing-version-comment
               template-injection undefined-property unpinned-uses
               workflow-concurrency workflow-files workflow-name
               workflow-triggers
             ]))
  end
end

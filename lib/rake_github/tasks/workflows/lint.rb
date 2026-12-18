# frozen_string_literal: true

require 'json'
require 'open3'
require 'rake_factory'

require_relative '../../exceptions'
require_relative '../../workflows'

module RakeGithub
  module Tasks
    module Workflows
      class Lint < RakeFactory::Task
        default_name :lint
        default_description(
          'Lint the GitHub Actions workflows and Dependabot configuration ' \
          'against the CI standard'
        )
        default_prerequisites(['arbitre:ensure'])

        parameter :binary, required: true
        parameter :directory, default: '.'

        action do |t|
          linted = t.send(:lint)
          structured = t.send(:check_structure)

          unless linted && structured
            raise Exceptions::WorkflowLintFailed,
                  'workflows do not follow the CI standard'
          end
        end

        private

        def lint
          system(
            binary,
            '--config-file', RakeGithub::Workflows::CONFIGURATION,
            '--strict-exit', '--no-baseline', '--no-online',
            chdir: directory
          )
        end

        def check_structure
          findings = RakeGithub::Workflows::Structure.new(facts).findings
          findings.each { |finding| $stdout.puts(finding) }
          findings.empty?
        end

        def facts
          output, status =
            Open3.capture2(binary, '--export-facts', chdir: directory)
          unless status.success?
            raise Exceptions::WorkflowLintFailed,
                  'arbitre could not export the facts of the workflows'
          end

          JSON.parse(output)
        end
      end
    end
  end
end

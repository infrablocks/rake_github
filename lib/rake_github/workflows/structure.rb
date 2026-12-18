# frozen_string_literal: true

require_relative 'finding'
require_relative 'workflow_structure'

module RakeGithub
  module Workflows
    # Asserts the rules of the CI standard which arbitre cannot express, from
    # the facts `arbitre --export-facts` prints.
    class Structure
      DIRECTORY = '.github/workflows'
      FILES = %w[pr.yaml main.yaml].freeze

      def initialize(facts)
        @workflows = facts.fetch('workflows')
      end

      def findings
        missing_files + @workflows.flat_map { |w| workflow_findings(w) }
      end

      private

      def missing_files
        present = @workflows.map { |workflow| workflow['path'] }

        FILES.map { |file| "#{DIRECTORY}/#{file}" }
             .reject { |path| present.include?(path) }
             .map do |path|
          Finding.new(path, nil, "workflow \"#{path}\" is missing",
                      'workflow-files')
        end
      end

      def workflow_findings(workflow)
        unless FILES.include?(File.basename(workflow['path']))
          return [unexpected_file(workflow)]
        end
        return [unparsed(workflow)] unless workflow['parsed']

        WorkflowStructure.new(workflow).findings
      end

      def unexpected_file(workflow)
        Finding.new(
          workflow['path'], nil,
          "only \"pr.yaml\" and \"main.yaml\" are allowed in \"#{DIRECTORY}\"",
          'workflow-files'
        )
      end

      def unparsed(workflow)
        Finding.new(
          workflow['path'], nil,
          'workflow could not be parsed, so its structure was not checked',
          'workflow-files'
        )
      end
    end
  end
end

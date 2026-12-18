# frozen_string_literal: true

require_relative 'finding'
require_relative 'job_structure'

module RakeGithub
  module Workflows
    class WorkflowStructure
      EXPECTED = {
        'pr.yaml' => { name: 'Pull Request', event: 'pull_request' },
        'main.yaml' => { name: 'Main', event: 'push' }
      }.freeze

      def initialize(workflow)
        @workflow = workflow
        @path = workflow['path']
        @file = File.basename(@path)
        @expected = EXPECTED.fetch(@file)
        @jobs = workflow['jobs'] || []
      end

      def findings
        [
          name, forbidden_triggers, required_trigger, concurrency,
          job_findings, shared_release_group
        ].flatten.compact
      end

      private

      def finding(location, message, rule)
        Finding.new(@path, location, message, rule)
      end

      def name
        actual = @workflow.dig('name', 'value')
        return if actual == @expected[:name]

        message = "workflow must be named \"#{@expected[:name]}\""
        message += ", not \"#{actual}\"" if actual
        finding(@workflow.dig('name', 'location'), message, 'workflow-name')
      end

      def events
        @workflow['events'] || []
      end

      def forbidden_triggers
        events.reject { |event| event['name'] == @expected[:event] }
              .map do |event|
          finding(
            event['location'],
            "trigger \"#{event['name']}\" is not allowed: #{@file} runs on " \
            "\"#{@expected[:event]}\" only",
            'workflow-triggers'
          )
        end
      end

      def required_trigger
        event = events.find { |e| e['name'] == @expected[:event] }
        if event.nil?
          finding(nil, "#{@file} must run on \"#{@expected[:event]}\"",
                  'workflow-triggers')
        elsif @file == 'main.yaml' && event['filters'] != main_filters
          finding(event['location'],
                  'main.yaml must run on pushes to "main" only',
                  'workflow-triggers')
        end
      end

      def main_filters
        { 'branches' => ['main'] }
      end

      def concurrency
        return unless @workflow['concurrency']

        finding(
          @workflow.dig('concurrency', 'location'),
          'concurrency must be set per job, never for the whole workflow: ' \
          'a cancelling group would cancel a job which publishes or ' \
          'creates cloud resources',
          'workflow-concurrency'
        )
      end

      def job_findings
        @jobs.map do |job|
          JobStructure.new(@file, @path, job, @jobs).findings
        end
      end

      def concurrency_of(id)
        @jobs.find { |job| job['id'] == id }&.fetch('concurrency', nil)
      end

      def shared_release_group
        prerelease = concurrency_of('prerelease')
        release = concurrency_of('release')
        group = release&.dig('group', 'value')
        return unless group && group == prerelease&.dig('group', 'value')

        finding(release['location'], shared_group_message(group),
                'job-concurrency')
      end

      def shared_group_message(group)
        'jobs "prerelease" and "release" must not share the concurrency ' \
          "group \"#{group}\": a release waiting for approval would " \
          'block later merges'
      end
    end
  end
end

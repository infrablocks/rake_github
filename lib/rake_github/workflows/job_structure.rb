# frozen_string_literal: true

require_relative 'finding'

module RakeGithub
  module Workflows
    class JobStructure
      CHECK_JOBS = %w[check test build].freeze
      RELEASE_JOBS = %w[prerelease release].freeze
      PR_ONLY_JOBS = %w[merge-pull-request].freeze
      RUNNER = 'ubuntu-latest'
      MAJOR_TAG_OWNERS = %w[actions infrablocks].freeze

      def initialize(file, path, job, jobs)
        @file = file
        @path = path
        @job = job
        @id = job['id']
        @sibling_ids = jobs.map { |sibling| sibling['id'] }
      end

      def findings
        [name, needs, runner, concurrency, action_pins].flatten.compact
      end

      private

      def finding(location, message, rule)
        Finding.new(@path, location, message, rule)
      end

      def name
        allowed = CHECK_JOBS + RELEASE_JOBS
        allowed += PR_ONLY_JOBS if @file == 'pr.yaml'
        return if allowed.include?(@id)

        finding(
          @job['location'],
          "job \"#{@id}\" is not allowed: jobs are \"check\", \"test\", " \
          '"build", "prerelease", "release" and, in pr.yaml only, ' \
          '"merge-pull-request"',
          'job-names'
        )
      end

      def needs
        (required_needs - (@job['needs'] || [])).map do |needed|
          finding(@job['location'],
                  "job \"#{@id}\" must need \"#{needed}\"", 'job-needs')
        end
      end

      def required_needs
        case @id
        when 'prerelease' then CHECK_JOBS & @sibling_ids
        when 'release' then ['prerelease']
        else []
        end
      end

      def runner
        return if @job['runs_on'] == [RUNNER]

        actual = (@job['runs_on'] || []).join(', ')
        finding(@job['location'],
                "job \"#{@id}\" must run on \"#{RUNNER}\", not \"#{actual}\"",
                'job-runner')
      end

      def concurrency
        concurrency = @job['concurrency']
        return missing_group if concurrency.nil?

        message = concurrency_message(concurrency)
        return unless message

        finding(concurrency['location'],
                "concurrency of job \"#{@id}\" must set #{message}",
                'job-concurrency')
      end

      def missing_group
        return unless @file == 'main.yaml' && RELEASE_JOBS.include?(@id)

        finding(@job['location'],
                "job \"#{@id}\" must set a concurrency group",
                'job-concurrency')
      end

      def concurrency_message(concurrency)
        cancels = concurrency['cancel_in_progress'] != 'false'
        queues = concurrency['queue'] == 'max'

        if @file == 'main.yaml' && (cancels || !queues)
          '"cancel-in-progress: false" and "queue: max": no run of ' \
            'main.yaml is cancelled or skipped'
        elsif !cancels && !queues
          '"queue: max": without it a waiting run is replaced by a newer one'
        end
      end

      def action_pins
        (@job['steps'] || []).filter_map do |step|
          uses = step['uses']
          next unless uses && major_tag_owner?(uses) && !major_tag?(uses)

          finding(step['location'],
                  "action \"#{uses['uses']}\" must be pinned to a major " \
                  'tag like "v4"',
                  'action-major-tag')
        end
      end

      def major_tag_owner?(uses)
        MAJOR_TAG_OWNERS.include?(uses['repository'].to_s.split('/').first)
      end

      def major_tag?(uses)
        uses['ref_kind'] == 'semver-tag' && uses['ref'].match?(/\Av\d+\z/)
      end
    end
  end
end

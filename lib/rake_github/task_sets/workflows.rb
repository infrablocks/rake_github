# frozen_string_literal: true

require 'rake_dependencies'

require_relative '../tasks'

module RakeGithub
  module TaskSets
    class Workflows
      ARBITRE_VERSION = '3.0.0'
      PLATFORM_CPU_NAMES = {
        x86_64: 'amd64',
        x64: 'amd64',
        x86: '386',
        arm64: 'arm64',
        aarch64: 'arm64'
      }.freeze

      def self.define(...)
        new(...).define_on(Rake.application)
      end

      def initialize(opts = {})
        @opts = opts
      end

      def define_on(application)
        in_namespaces(application, [@opts[:namespace], :workflows].compact) do
          arbitre_task_set.define_on(application)
          Tasks::Workflows::Lint.define(binary:, directory:)
        end
        self
      end

      private

      def in_namespaces(application, namespaces, &block)
        return block.call if namespaces.empty?

        application.in_namespace(namespaces.first) do
          in_namespaces(application, namespaces.drop(1), &block)
        end
      end

      def arbitre_task_set
        RakeDependencies::TaskSets::All.new(
          namespace: :arbitre, dependency: 'arbitre', version:, path:,
          type: :tar_gz, platform_cpu_names: PLATFORM_CPU_NAMES,
          uri_template:, file_name_template: 'arbitre<%= @ext %>',
          needs_fetch: ->(_) { !File.exist?(binary) }
        )
      end

      def uri_template
        'https://github.com/jdx/arbitre/releases/download/' \
          'v<%= @version %>/arbitre_<%= @version %>_' \
          '<%= @platform_os_name %>_<%= @platform_cpu_name %><%= @ext %>'
      end

      def version
        @opts[:version] || ARBITRE_VERSION
      end

      # Outside the repository, so that no repository has to ignore it, and
      # per version, so that a new version is fetched when the gem moves on.
      def path
        @path ||= @opts[:path] || File.join(
          ENV['XDG_CACHE_HOME'] || File.join(Dir.home, '.cache'),
          'rake_github', 'arbitre', version
        )
      end

      def binary
        File.join(path, 'bin', 'arbitre')
      end

      def directory
        @opts[:directory] || '.'
      end
    end
  end
end

# frozen_string_literal: true

module RakeGithub
  module Workflows
    Finding = Struct.new(:path, :location, :message, :rule) do
      def to_s
        line = location&.fetch('line', nil) || 1
        column = location&.fetch('column', nil) || 1

        "#{path}:#{line}:#{column}: #{message} [#{rule}]"
      end
    end
  end
end

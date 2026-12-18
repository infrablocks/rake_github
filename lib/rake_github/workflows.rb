# frozen_string_literal: true

require_relative 'workflows/finding'
require_relative 'workflows/structure'

module RakeGithub
  module Workflows
    CONFIGURATION = File.expand_path('workflows/arbitre.yaml', __dir__)
  end
end

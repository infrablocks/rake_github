# frozen_string_literal: true

require 'json'
require 'rbconfig'
require 'tmpdir'

# Stands in for the arbitre binary: records how it was called, prints the
# given facts for --export-facts and exits with the given status otherwise.
class FakeArbitre
  attr_reader :binary

  def initialize(directory, facts:, lint_status: 0, facts_status: 0,
                 quiet: false)
    @calls = File.join(directory, 'calls.jsonl')
    @binary = File.join(directory, 'arbitre')
    facts_path = File.join(directory, 'facts.json')
    File.write(facts_path, JSON.generate(facts))
    @quiet = quiet
    File.write(@binary, script(facts_path, lint_status, facts_status))
    File.chmod(0o755, @binary)
  end

  def calls
    return [] unless File.exist?(@calls)

    File.readlines(@calls).map { |line| JSON.parse(line) }
  end

  private

  def script(facts_path, lint_status, facts_status)
    <<~RUBY
      #!#{RbConfig.ruby}
      require 'json'
      File.write(#{@calls.inspect},
                 JSON.generate('args' => ARGV, 'directory' => Dir.pwd) + "\\n",
                 mode: 'a')
      if ARGV.include?('--export-facts')
        print File.read(#{facts_path.inspect})
        exit #{facts_status}
      end
      puts 'arbitre findings' unless #{@quiet}
      exit #{lint_status}
    RUBY
  end
end

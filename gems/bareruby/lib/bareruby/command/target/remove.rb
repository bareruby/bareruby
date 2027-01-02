# frozen_string_literal: true

require "bundler"
require "optparse"
require "yaml"
require_relative "../../target_file"
require_relative "../../target_selection"

module BareRuby
  module Command
    module Target
      class Remove
        def initialize(argv)
          @argv = argv
        end

        def run
          target_file = TargetFile.new(Bundler.root)
          targets = target_file.read
          target = TargetSelection.new(targets).select(parse_names).first
          target_file.write(targets - [target])
          $stdout.puts "Removed this target from #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
        end

        private

        def parse_names
          names = []
          parser = OptionParser.new
          parser.on("--target NAME") { |name| names << name }
          parser.parse(@argv)
          names
        end
      end
    end
  end
end

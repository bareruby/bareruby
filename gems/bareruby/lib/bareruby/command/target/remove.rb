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
          name = parse_name
          target_file = TargetFile.new(Bundler.root)
          targets = target_file.read
          target = TargetSelection.new(targets).select([name]).first
          target_file.write(targets - [target])
          $stdout.puts "Removed this target from #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
        end

        private

        def parse_name
          names = []
          parser = OptionParser.new
          parser.on("--target NAME") { |name| names << name }
          parser.parse(@argv)
          raise Error, "specify the target to remove with --target NAME" if names.empty?
          raise Error, "specify only one --target NAME" if names.size > 1

          names.first
        rescue OptionParser::ParseError => e
          raise Error, e.message
        end
      end
    end
  end
end

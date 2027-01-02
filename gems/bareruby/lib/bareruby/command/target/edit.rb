# frozen_string_literal: true

require "bundler"
require "optparse"
require "yaml"
require_relative "../../target_file"
require_relative "../../target_selection"

module BareRuby
  module Command
    module Target
      class Edit
        def initialize(argv)
          @argv = argv
        end

        def run
          names, values = parse_options
          target_file = TargetFile.new(Bundler.root)
          targets = target_file.read
          target = TargetSelection.new(targets).select(names).first
          target.merge!(values)
          target_file.write(targets)
          $stdout.puts "Changed this target in #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
        end

        private

        def parse_options
          names = []
          values = {}
          parser = OptionParser.new
          parser.on("--target NAME") { |name| names << name }
          parser.on("--name VALUE") { |value| values["name"] = value }
          parser.on("--app-root-file VALUE") { |value| values["app_root_file"] = value }
          parser.parse(@argv)
          [names, values]
        end
      end
    end
  end
end

# frozen_string_literal: true

require "bundler"
require "optparse"
require "yaml"
require_relative "../../adapter_loader"
require_relative "../../target_file"

module BareRuby
  module Command
    module Target
      class Add
        ITEMS = %w[name machine binding app_root_file].freeze

        def initialize(argv)
          @argv = argv
        end

        def run
          target = parse_target
          AdapterLoader.new.load(target)
          target_file = TargetFile.new(Bundler.root)
          target_file.write([*target_file.read, target])
          $stdout.puts "Added this target to #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
        end

        private

        def parse_target
          target = { **ITEMS.to_h { |item| [item, nil] }, "boards" => [] }
          parser = OptionParser.new
          ITEMS.each { |item| parser.on("--#{item.tr("_", "-")} VALUE") { |value| target[item] = value } }
          parser.parse(@argv)
          target
        end
      end
    end
  end
end

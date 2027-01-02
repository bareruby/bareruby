# frozen_string_literal: true

require "bundler"
require "optparse"
require "yaml"
require_relative "../../adapter_loader"
require_relative "../../plugin_loader"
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
          target["binding"] ||= default_binding(target["machine"])
          check_items(target)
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
        rescue OptionParser::ParseError => e
          raise Error, e.message
        end

        def default_binding(machine)
          loader = PluginLoader.new(:machine)
          return unless loader.available?(machine)

          bindings = loader.load(machine).adapters.keys
          bindings.first if bindings.one?
        end

        def check_items(target)
          missing = ITEMS.reject { |item| target[item] }
          # Only the machine gem knows whether --binding can be left out. When the gem is not in the bundle,
          # AdapterLoader reports the gem instead.
          missing.delete("binding") if target["machine"] && !PluginLoader.new(:machine).available?(target["machine"])
          return if missing.empty?

          options = missing.map { |item| "--#{item.tr("_", "-")}" }
          raise Error, "specify the missing options: #{options.join(", ")}"
        end
      end
    end
  end
end

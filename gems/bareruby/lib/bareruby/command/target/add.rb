# frozen_string_literal: true

require "bundler"
require "optparse"
require "yaml"
require_relative "../../adapter_loader"
require_relative "../../machine_catalog"
require_relative "../../plugin_loader"
require_relative "../../prompt"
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
          prompt = Prompt.new
          prompt.terminal? ? ask_missing_items(target, prompt) : check_target(target)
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

        def ask_missing_items(target, prompt)
          target["machine"] ||= choose_machine(prompt)
          target["binding"] ||= default_binding(target["machine"]) || choose_binding(target["machine"], prompt)
          AdapterLoader.new.load(target)
          target["name"] ||= prompt.ask("Name of the target")
          target["app_root_file"] ||= prompt.ask("File to run", default: "app/main.rb")
        end

        def choose_machine(prompt)
          choices = MachineCatalog.new.machines.map do |machine|
            [machine == "host" ? "host (try without a board)" : machine, machine]
          end
          prompt.choose("Which machine do you use?", choices)
        end

        def choose_binding(machine, prompt)
          bindings = supported_bindings(machine)
          # AdapterLoader reports the machine gem that is not in the bundle.
          return if bindings.empty?

          prompt.choose("Which binding do you use?", bindings.map { |binding| [binding, binding] })
        end

        def check_target(target)
          target["binding"] ||= default_binding(target["machine"])
          check_items(target)
          AdapterLoader.new.load(target)
        end

        def default_binding(machine)
          bindings = supported_bindings(machine)
          bindings.first if bindings.one?
        end

        def supported_bindings(machine)
          loader = PluginLoader.new(:machine)
          loader.available?(machine) ? loader.load(machine).adapters.keys : []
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

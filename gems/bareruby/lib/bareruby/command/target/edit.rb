# frozen_string_literal: true

require "bundler"
require "fileutils"
require "optparse"
require "yaml"
require_relative "../../prompt"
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
          prompt = Prompt.new
          check_options(names, values, prompt)
          target_file = TargetFile.new(Bundler.root)
          targets = target_file.read
          target = select_target(names, targets, prompt)
          values = ask_values(target, prompt) if values.empty?
          change_target(target, values, targets, target_file)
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
        rescue OptionParser::ParseError => e
          raise Error, e.message
        end

        def check_options(names, values, prompt)
          raise Error, "specify only one --target NAME" if names.size > 1
          return if prompt.terminal?
          raise Error, "specify the target to edit with --target NAME" if names.empty?
          raise Error, "specify --name, --app-root-file, or both" if values.empty?
        end

        def select_target(names, targets, prompt)
          name = names.first || choose_name(targets, prompt)
          TargetSelection.new(targets).select([name]).first
        end

        def choose_name(targets, prompt)
          # When a user deletes every target by hand, the value of targets can be empty instead of [].
          names = [*targets].map { |target| target["name"] }
          raise Error, <<~TEXT.chomp if names.empty?
            no targets are registered in #{TargetFile::PATH}.
            Run `bareruby target add` to register a target.
          TEXT

          prompt.choose("Which target do you edit?", names.map { |name| [name, name] })
        end

        def ask_values(target, prompt)
          {
            "name" => prompt.ask("Name of the target", default: target["name"]),
            "app_root_file" => prompt.ask("File to run", default: target["app_root_file"])
          }
        end

        def change_target(target, values, targets, target_file)
          name = target["name"]
          target.merge!(values)
          target_file.write(targets)
          $stdout.puts "Changed this target in #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
          remove_generated_files(name)
        end

        # Users can write any name by hand. This compares names instead of making paths from the name,
        # because a path that contains a name such as "" or "../app" is not a directory of this target.
        def remove_generated_files(name)
          Dir.glob("{.bareruby/compile,.bareruby/build,build}/*", base: Bundler.root).each do |path|
            FileUtils.rm_r(File.join(Bundler.root, path)) if File.basename(path) == name
          end
        end
      end
    end
  end
end

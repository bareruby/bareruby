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
      class Remove
        def initialize(argv)
          @argv = argv
        end

        def run
          prompt = Prompt.new
          name = parse_name(prompt)
          target_file = TargetFile.new(Bundler.root)
          targets = target_file.read
          name ||= choose_name(targets, prompt)
          target = TargetSelection.new(targets).select([name]).first
          target_file.write(targets - [target])
          $stdout.puts "Removed this target from #{TargetFile::PATH}:", "", YAML.dump([target]).delete_prefix("---\n")
          remove_generated_files(name)
        end

        private

        def parse_name(prompt)
          names = []
          parser = OptionParser.new
          parser.on("--target NAME") { |name| names << name }
          parser.parse(@argv)
          raise Error, "specify only one --target NAME" if names.size > 1
          raise Error, "specify the target to remove with --target NAME" if names.empty? && !prompt.terminal?

          names.first
        rescue OptionParser::ParseError => e
          raise Error, e.message
        end

        def choose_name(targets, prompt)
          # When a user deletes every target by hand, the value of targets can be empty instead of [].
          names = [*targets].map { |target| target["name"] }
          raise Error, <<~TEXT.chomp if names.empty?
            no targets are registered in #{TargetFile::PATH}.
            Run `bareruby target add` to register a target.
          TEXT

          prompt.choose("Which target do you remove?", names.map { |name| [name, name] })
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

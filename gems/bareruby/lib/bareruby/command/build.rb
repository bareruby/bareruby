# frozen_string_literal: true

require "bundler"
require "optparse"
require_relative "../adapter_loader"
require_relative "../step/build"
require_relative "../target_file"
require_relative "../target_selection"

module BareRuby
  module Command
    class Build
      def initialize(argv)
        @argv = argv
      end

      def run
        select_targets(parse_names).each { |target| build(target, AdapterLoader.new.load(target)) }
      end

      private

      def parse_names
        names = []
        parser = OptionParser.new
        parser.on("--target NAME") { |name| names << name }
        arguments = parser.parse(@argv)
        raise Error, "invalid argument: #{arguments.join(" ")}" unless arguments.empty?

        names
      rescue OptionParser::ParseError => e
        raise Error, e.message
      end

      def select_targets(names)
        # When a user deletes every target by hand, the value of targets can be empty instead of [].
        targets = [*TargetFile.new(Bundler.root).read]
        return TargetSelection.new(targets).select(names) unless names.empty?
        raise Error, <<~TEXT.chomp if targets.empty?
          no targets are registered in #{TargetFile::PATH}.
          Run `bareruby target add` to register a target.
        TEXT

        targets
      end

      def build(target, adapter)
        Step::Build.new(target, adapter).run.each do |path|
          $stdout.puts "Created #{path.delete_prefix("#{Bundler.root}/")}"
        end
      end
    end
  end
end

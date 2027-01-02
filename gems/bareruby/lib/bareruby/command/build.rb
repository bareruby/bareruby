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
        targets = TargetFile.new(Bundler.root).read
        names.empty? ? targets : TargetSelection.new(targets).select(names)
      end

      def build(target, adapter)
        Step::Build.new(target, adapter).run.each do |path|
          $stdout.puts "Created #{path.delete_prefix("#{Bundler.root}/")}"
        end
      end
    end
  end
end

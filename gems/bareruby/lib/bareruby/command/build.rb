# frozen_string_literal: true

require "bundler"
require_relative "../adapter_loader"
require_relative "../step/build"
require_relative "../target_file"

module BareRuby
  module Command
    class Build
      def initialize(argv)
        @argv = argv
      end

      def run
        TargetFile.new(Bundler.root).read.each { |target| build(target, AdapterLoader.new.load(target)) }
      end

      private

      def build(target, adapter)
        Step::Build.new(target, adapter).run.each do |path|
          $stdout.puts "Created #{path.delete_prefix("#{Bundler.root}/")}"
        end
      end
    end
  end
end

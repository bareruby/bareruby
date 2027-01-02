# frozen_string_literal: true

require "bundler"

module BareRuby
  module Step
    class Build
      def initialize(target, adapter)
        @name = target["name"]
        @adapter = adapter
        @compile_directory = File.join(Bundler.root, ".bareruby/compile", @name)
      end

      def run
        @adapter.install_tools
        check_manifest
      end

      private

      def manifest_path = File.join(@compile_directory, "build_manifest.yml")

      def check_manifest
        return if File.exist?(manifest_path)

        raise Error, <<~TEXT.chomp
          the target #{@name} is not compiled.
          Run `bareruby compile --target #{@name}` before the build.
        TEXT
      end
    end
  end
end

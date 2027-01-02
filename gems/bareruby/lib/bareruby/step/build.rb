# frozen_string_literal: true

require "bundler"
require "yaml"

module BareRuby
  module Step
    class Build
      def initialize(target, adapter)
        @name = target["name"]
        @adapter = adapter
        @compile_directory = File.join(Bundler.root, ".bareruby/compile", @name)
        @work_directory = File.join(Bundler.root, ".bareruby/build", @name)
      end

      def run
        @adapter.install_tools
        check_manifest
        build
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

      def build
        manifest = YAML.safe_load_file(manifest_path)
        @adapter.build(
          generated_sources: manifest["generated_sources"].map { |path| File.join(@compile_directory, path) },
          native_sources: manifest["native_sources"],
          include_directory: @compile_directory,
          work_directory: @work_directory
        )
      end
    end
  end
end

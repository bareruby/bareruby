# frozen_string_literal: true

require "bundler"
require "fileutils"
require "yaml"

module BareRuby
  module Step
    class Build
      def initialize(target, adapter)
        @name = target["name"]
        @adapter = adapter
        @compile_directory = File.join(Bundler.root, ".bareruby/compile", @name)
        @work_directory = File.join(Bundler.root, ".bareruby/build", @name)
        @artifact_directory = File.join(Bundler.root, "build", @name)
      end

      def run
        @adapter.install_tools
        check_manifest
        remove_artifacts
        FileUtils.mkdir_p(@work_directory)
        artifacts = build
        FileUtils.mkdir_p(@artifact_directory)
        FileUtils.cp(artifacts, @artifact_directory)
        artifacts.map { |path| File.join(@artifact_directory, File.basename(path)) }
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

      # Users can write any name by hand. This compares names instead of using the path made from the name,
      # because a path that contains a name such as "" or "../app" is not a directory of this target.
      def remove_artifacts
        Dir.glob("build/*", base: Bundler.root).each do |path|
          FileUtils.rm_r(File.join(Bundler.root, path)) if File.basename(path) == @name
        end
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

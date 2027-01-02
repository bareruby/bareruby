# frozen_string_literal: true

require "tsort"
require_relative "plugin_loader"

module BareRuby
  class LibraryFiles
    def initialize(target)
      @target = target
    end

    def libraries
      library_roots = library_gemspecs.map(&:gem_dir)
      paths = library_roots.flat_map { |root| Dir.glob("library/**/*.rb", base: root) }.uniq
      paths.to_h do |path|
        files = [*library_roots, *implementation_roots].map { |root| File.join(root, path) }
        [path.delete_prefix("library/").delete_suffix(".rb"), files.select { |file| File.exist?(file) }]
      end
    end

    def core_implementations
      implementation_roots.flat_map do |root|
        # The order of Dir.glob alone would put kernel/clock.rb before kernel.rb.
        Dir.glob("core/**/*.rb", base: root).map { |path| File.join(root, path) }.sort
      end
    end

    private

    def library_gemspecs
      gemspecs = Gem.loaded_specs.values.select { |gemspec| gemspec.metadata.key?("bareruby_library") }.sort_by(&:name)
      each_dependency = ->(gemspec, &block) { dependencies(gemspec, gemspecs).each(&block) }
      TSort.tsort(gemspecs.method(:each), each_dependency)
    end

    def dependencies(gemspec, gemspecs)
      names = gemspec.runtime_dependencies.map(&:name)
      gemspecs.select { |other| names.include?(other.name) }
    end

    def implementation_roots
      [PluginLoader.new(:binding).root(@target["binding"]), PluginLoader.new(:machine).root(@target["machine"])]
    end
  end
end

# frozen_string_literal: true

require "tsort"
require_relative "plugin_loader"

module BareRuby
  class LibraryFiles
    def initialize(target)
      @target = target
    end

    def libraries
      gemspecs = library_gemspecs
      gemspecs.each { |gemspec| check_plugin(gemspec) }
      library_roots = gemspecs.map(&:gem_dir)
      roots = library_roots + implementation_roots
      paths = library_roots.flat_map { |root| Dir.glob("library/**/*.rb", base: root) }.uniq
      paths.to_h { |path| [path.delete_prefix("library/").delete_suffix(".rb"), existing_files(roots, path)] }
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

    def check_plugin(gemspec)
      require_plugin(gemspec.name)
      find_class(gemspec.name, gemspec.metadata["bareruby_library"])
    end

    def require_plugin(gem_name)
      require gem_name.tr("-", "/")
    rescue LoadError => e
      raise Error, "the gem #{gem_name} cannot be loaded: #{e.message}"
    end

    def find_class(gem_name, class_name)
      Kernel.const_get(class_name)
    rescue NameError
      raise Error, "the gem #{gem_name} does not define #{class_name}"
    end

    def existing_files(roots, path)
      roots.map { |root| File.join(root, path) }.select { |file| File.exist?(file) }
    end

    def implementation_roots
      [PluginLoader.new(:binding).root(@target["binding"]), PluginLoader.new(:machine).root(@target["machine"])]
    end
  end
end

# frozen_string_literal: true

require_relative "plugin_loader"

module BareRuby
  class LibraryFiles
    def initialize(target)
      @target = target
    end

    def core_implementations
      implementation_roots.flat_map do |root|
        # The order of Dir.glob alone would put kernel/clock.rb before kernel.rb.
        Dir.glob("core/**/*.rb", base: root).map { |path| File.join(root, path) }.sort
      end
    end

    private

    def implementation_roots
      [PluginLoader.new(:binding).root(@target["binding"]), PluginLoader.new(:machine).root(@target["machine"])]
    end
  end
end

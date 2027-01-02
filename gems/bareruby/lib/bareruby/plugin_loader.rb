# frozen_string_literal: true

module BareRuby
  class PluginLoader
    BUILT_IN = {
      machine: {
        "host" => { require_path: "bareruby/machine/host", class_name: "BareRuby::Machine::Host" }
      }
    }.freeze

    def initialize(kind)
      @kind = kind
    end

    def load(value)
      plugin = BUILT_IN.dig(@kind, value) || gem_plugin("bareruby-#{@kind}-#{value}")
      require plugin[:require_path]
      Kernel.const_get(plugin[:class_name]).new
    end

    private

    def gem_plugin(gem_name)
      {
        require_path: gem_name.tr("-", "/"),
        class_name: Gem.loaded_specs[gem_name].metadata["bareruby_#{@kind}"]
      }
    end
  end
end

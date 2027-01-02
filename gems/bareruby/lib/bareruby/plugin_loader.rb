# frozen_string_literal: true

module BareRuby
  class PluginLoader
    BUILT_IN = {
      machine: {
        "host" => { require_path: "bareruby/machine/host", class_name: "BareRuby::Machine::Host" }
      },
      binding: {
        "host" => { require_path: "bareruby/binding/host", class_name: "BareRuby::Binding::Host" }
      }
    }.freeze

    def initialize(kind)
      @kind = kind
    end

    def gem_name(value)
      "bareruby-#{@kind}-#{value}"
    end

    def available?(value)
      BUILT_IN[@kind].key?(value) || Gem.loaded_specs.key?(gem_name(value))
    end

    def root(value)
      return File.expand_path("../../#{@kind}/#{value}", __dir__) if BUILT_IN[@kind].key?(value)

      Gem.loaded_specs[gem_name(value)].gem_dir
    end

    def load(value)
      gem_name = gem_name(value)
      plugin = BUILT_IN.dig(@kind, value) || gem_plugin(gem_name)
      require_plugin(gem_name, plugin[:require_path])
      find_class(gem_name, plugin[:class_name]).new
    end

    private

    def gem_plugin(gem_name)
      {
        require_path: gem_name.tr("-", "/"),
        class_name: Gem.loaded_specs[gem_name].metadata["bareruby_#{@kind}"]
      }
    end

    def require_plugin(gem_name, require_path)
      require require_path
    rescue LoadError => e
      raise Error, "the gem #{gem_name} cannot be loaded: #{e.message}"
    end

    def find_class(gem_name, class_name)
      Kernel.const_get(class_name)
    rescue NameError
      raise Error, "the gem #{gem_name} does not define #{class_name}"
    end
  end
end

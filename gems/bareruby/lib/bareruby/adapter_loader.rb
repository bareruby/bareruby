# frozen_string_literal: true

require_relative "plugin_loader"

module BareRuby
  class AdapterLoader
    def load(target)
      machine = load_plugin(target, :machine)
      declaration = find_declaration(target, machine.adapters)
      binding = load_plugin(target, :binding, declaration[:requirement])
      machine_gem_name = PluginLoader.new(:machine).gem_name(target["machine"])
      check_binding_version(target, machine_gem_name, declaration[:requirement]) if declaration[:requirement]
      require_adapter(machine_gem_name, declaration[:require_path])
      find_class(machine_gem_name, declaration[:class_name]).new(machine:, binding:)
    end

    private

    def load_plugin(target, kind, requirement = nil)
      value = target[kind.to_s]
      loader = PluginLoader.new(kind)
      return loader.load(value) if loader.available?(value)

      gem_name = loader.gem_name(value)
      raise Error, <<~TEXT.chomp
        the gem #{gem_name} is not in the bundle.
        The #{target_label(target)} needs it for the #{kind} #{value}.
        Add this line to Gemfile, then run `bundle install`:

          gem #{[gem_name, requirement].compact.map(&:inspect).join(", ")}
      TEXT
    end

    def find_declaration(target, adapters)
      adapters.fetch(target["binding"]) do |binding|
        raise Error, <<~TEXT.chomp
          the machine #{target["machine"]} of the #{target_label(target)} does not support the binding #{binding}.
          Bindings that the machine supports: #{adapters.keys.join(", ")}
        TEXT
      end
    end

    def target_label(target)
      # The user has not given the name yet when target add checks the gems before it asks for the name.
      ["target", target["name"]].compact.join(" ")
    end

    def check_binding_version(target, machine_gem_name, requirement)
      binding_gemspec = Gem.loaded_specs[PluginLoader.new(:binding).gem_name(target["binding"])]
      return if Gem::Requirement.new(requirement).satisfied_by?(binding_gemspec.version)

      raise Error, <<~TEXT.chomp
        the gem #{machine_gem_name} requires #{binding_gemspec.name} #{requirement}.
        The version of #{binding_gemspec.name} in the bundle is #{binding_gemspec.version}.
      TEXT
    end

    def require_adapter(machine_gem_name, require_path)
      require require_path
    rescue LoadError => e
      raise Error, "the gem #{machine_gem_name} cannot load #{require_path}:\n#{e.message}"
    end

    def find_class(machine_gem_name, class_name)
      Kernel.const_get(class_name)
    rescue NameError
      raise Error, "the gem #{machine_gem_name} does not define #{class_name}"
    end
  end
end

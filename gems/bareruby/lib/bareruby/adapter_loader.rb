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
      require declaration[:require_path]
      Kernel.const_get(declaration[:class_name]).new(machine:, binding:)
    end

    private

    def load_plugin(target, kind, requirement = nil)
      value = target[kind.to_s]
      loader = PluginLoader.new(kind)
      return loader.load(value) if loader.available?(value)

      gem_name = loader.gem_name(value)
      raise Error, <<~TEXT.chomp
        the gem #{gem_name} is not in the bundle.
        The target #{target["name"]} needs it for the #{kind} #{value}.
        Add this line to Gemfile, then run `bundle install`:

          gem #{[gem_name, requirement].compact.map(&:inspect).join(", ")}
      TEXT
    end

    def find_declaration(target, adapters)
      adapters.fetch(target["binding"]) do |binding|
        raise Error, <<~TEXT.chomp
          the machine #{target["machine"]} of the target #{target["name"]} does not support the binding #{binding}.
          Bindings that the machine supports: #{adapters.keys.join(", ")}
        TEXT
      end
    end

    def check_binding_version(target, machine_gem_name, requirement)
      binding_gemspec = Gem.loaded_specs[PluginLoader.new(:binding).gem_name(target["binding"])]
      return if Gem::Requirement.new(requirement).satisfied_by?(binding_gemspec.version)

      raise Error, <<~TEXT.chomp
        the gem #{machine_gem_name} requires #{binding_gemspec.name} #{requirement}.
        The version of #{binding_gemspec.name} in the bundle is #{binding_gemspec.version}.
      TEXT
    end
  end
end

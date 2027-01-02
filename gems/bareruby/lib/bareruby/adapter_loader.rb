# frozen_string_literal: true

require_relative "plugin_loader"

module BareRuby
  class AdapterLoader
    def load(target)
      machine = load_plugin(target, :machine)
      declaration = machine.adapters[target["binding"]]
      binding = load_plugin(target, :binding, declaration[:requirement])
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
  end
end

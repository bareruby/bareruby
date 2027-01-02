# frozen_string_literal: true

require_relative "plugin_loader"

module BareRuby
  class AdapterLoader
    def load(target)
      machine = PluginLoader.new(:machine).load(target["machine"])
      declaration = machine.adapters[target["binding"]]
      binding = PluginLoader.new(:binding).load(target["binding"])
      require declaration[:require_path]
      Kernel.const_get(declaration[:class_name]).new(machine:, binding:)
    end
  end
end

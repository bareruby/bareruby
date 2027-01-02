# frozen_string_literal: true

require_relative "plugin_loader"

module BareRuby
  class MachineCatalog
    GEM_NAME_PREFIX = "bareruby-machine-"

    def machines
      listed, misnamed = machine_gem_names.partition { |name| name.start_with?(GEM_NAME_PREFIX) }
      misnamed.each do |name|
        warn "bareruby: warning: the gem #{name} is not listed because its name does not start with #{GEM_NAME_PREFIX}"
      end
      PluginLoader::BUILT_IN[:machine].keys + listed.map { |name| name.delete_prefix(GEM_NAME_PREFIX) }
    end

    private

    def machine_gem_names
      Gem.loaded_specs.values.select { |gemspec| gemspec.metadata.key?("bareruby_machine") }.map(&:name).sort
    end
  end
end

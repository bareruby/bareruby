# frozen_string_literal: true

require_relative "../../machine_catalog"
require_relative "../../plugin_loader"

module BareRuby
  module Command
    module Target
      class List
        def initialize(argv)
          @argv = argv
        end

        def run
          rows = [%w[MACHINE BINDING]]
          MachineCatalog.new.machines.each do |machine|
            bindings(machine).each { |binding| rows << [machine, binding] }
          end
          width = rows.map { |machine, _| machine.size }.max
          rows.each { |machine, binding| $stdout.puts "#{machine.ljust(width)}  #{binding}" }
        end

        private

        def bindings(machine)
          PluginLoader.new(:machine).load(machine).adapters.keys
        rescue Error => e
          warn "bareruby: warning: #{e.message}"
          []
        end
      end
    end
  end
end

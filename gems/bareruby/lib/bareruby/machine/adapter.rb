# frozen_string_literal: true

module BareRuby
  module Machine
    class Adapter
      attr_reader :machine, :binding

      def initialize(machine:, binding:)
        @machine = machine
        @binding = binding
      end

      def simulator? = false
      def install_tools = binding.install_tools(self)
      def cxx_command = binding.cxx_command(self)
      def build(...) = binding.build(self, ...)
    end
  end
end

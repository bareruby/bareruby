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
    end
  end
end

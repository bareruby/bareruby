# frozen_string_literal: true

module BareRuby
  module Step
    class Build
      def initialize(target, adapter)
        @target = target
        @adapter = adapter
      end

      def run
        @adapter.install_tools
      end
    end
  end
end

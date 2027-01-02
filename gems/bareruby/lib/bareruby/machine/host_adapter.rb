# frozen_string_literal: true

require_relative "adapter"

module BareRuby
  module Machine
    class HostAdapter < Adapter
      def simulator? = true
    end
  end
end

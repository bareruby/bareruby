# frozen_string_literal: true

require_relative "base"

module BareRuby
  module Machine
    class Host < Base
      def adapters
        {
          "host" => {
            class_name: "BareRuby::Machine::HostAdapter",
            require_path: "bareruby/machine/host_adapter"
          }
        }
      end
    end
  end
end

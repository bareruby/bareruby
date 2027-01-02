# frozen_string_literal: true

module Example
  module Machine
    class Plugin < BareRuby::Machine::Base
      def adapters
        {
          "example-sdk" => {
            class_name: "Example::Machine::SDKAdapter",
            require_path: "example/machine/sdk_adapter"
          }
        }
      end
    end
  end
end

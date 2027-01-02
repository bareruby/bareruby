# frozen_string_literal: true

module BareRuby
  module Machine
    module MissingAdapterClass
      class Plugin < BareRuby::Machine::Base
        def adapters
          {
            "example-first_sdk" => {
              class_name: "BareRuby::Machine::MissingAdapterClass::FirstSDKAdapter",
              require_path: "bareruby/machine/missing_adapter_class/first_sdk_adapter"
            }
          }
        end
      end
    end
  end
end

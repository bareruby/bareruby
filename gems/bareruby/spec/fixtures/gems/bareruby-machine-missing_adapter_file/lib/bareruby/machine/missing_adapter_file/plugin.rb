# frozen_string_literal: true

module BareRuby
  module Machine
    module MissingAdapterFile
      class Plugin < BareRuby::Machine::Base
        def adapters
          {
            "example-first_sdk" => {
              class_name: "BareRuby::Machine::MissingAdapterFile::FirstSDKAdapter",
              require_path: "bareruby/machine/missing_adapter_file/first_sdk_adapter"
            }
          }
        end
      end
    end
  end
end

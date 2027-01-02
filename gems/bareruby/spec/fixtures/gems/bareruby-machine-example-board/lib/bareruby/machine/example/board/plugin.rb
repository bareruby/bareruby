# frozen_string_literal: true

module BareRuby
  module Machine
    module Example
      module Board
        class Plugin < BareRuby::Machine::Base
          def adapters
            {
              "example-first_sdk" => {
                class_name: "BareRuby::Machine::Example::Board::FirstSDKAdapter",
                require_path: "bareruby/machine/example/board/first_sdk_adapter", requirement: "~> 0.1"
              },
              "example-second_sdk" => {
                class_name: "BareRuby::Machine::Example::Board::SecondSDKAdapter",
                require_path: "bareruby/machine/example/board/second_sdk_adapter"
              }
            }
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Numbers the C++ names of the program. A node may take a second name, so the names are counted apart from the
          # nodes that have one.
          class NameCounter
            def initialize
              @count = 0
            end

            def numbered(name) = "#{name}_#{@count += 1}"
          end
        end
      end
    end
  end
end

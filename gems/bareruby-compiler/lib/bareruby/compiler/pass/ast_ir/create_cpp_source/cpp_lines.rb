# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # The lines of each C++ construct start at column 0. The code that writes a construct around them nests them.
          module CppLines
            module_function

            def nested(lines) = lines.map { "  #{it}" }
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        module TypeName
          module_function

          def nilable?(type) = type.end_with?("?")

          def non_nil(type) = type.to_s.delete_suffix("?").to_sym

          def nilable(type) = type == :nil || nilable?(type) ? type : :"#{type}?"

          def integer?(type) = type.match?(/\AU?Int(?:8|16|32|64)\z/)

          def singleton?(type) = type.start_with?("#<Class:")
        end
      end
    end
  end
end

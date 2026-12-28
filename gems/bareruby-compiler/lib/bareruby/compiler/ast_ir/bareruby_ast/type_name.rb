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
        end
      end
    end
  end
end

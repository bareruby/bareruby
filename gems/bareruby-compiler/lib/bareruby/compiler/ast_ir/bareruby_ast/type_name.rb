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

          def singleton_of(class_name) = :"#<Class:#{class_name}>"

          def class_of_singleton(type) = non_nil(type).to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym

          def array?(type) = type.start_with?("Array[")

          def element(type) = non_nil(type).to_s.delete_prefix("Array[").delete_suffix("]").to_sym

          def range?(type) = type.start_with?("Range[")

          # The type of an end can contain ", " inside its brackets, so split(", ") would also cut inside that type.
          def ends(type)
            names = non_nil(type).to_s.delete_prefix("Range[").delete_suffix("]")
            comma = (0...names.size).find do |index|
              left = names[0, index]
              names[index, 2] == ", " && left.count("[({") == left.count("])}")
            end
            [names[0, comma].to_sym, names[(comma + 2)..].to_sym]
          end

          def proc?(type) = type.start_with?("Proc[")

          def enclosing(type)
            names = type.to_s.split("::")
            (1...names.size).map { names.first(it).join("::").to_sym }
          end
        end
      end
    end
  end
end

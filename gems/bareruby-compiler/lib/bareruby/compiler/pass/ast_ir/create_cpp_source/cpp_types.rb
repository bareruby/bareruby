# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # The class that includes this module tells which classes have a struct by instance? and struct_type.
          module CppTypes
            FROZEN_TYPES = /\A(?:U?Int\d+|Float|Bool|Symbol|nil)\z/
            CPP_TYPES = {
              Float: "float", Bool: "bool", Bool?: "uint8_t", Symbol: "uint32_t", Symbol?: "uint32_t",
              String: "::BareRuby::String*", String?: "::BareRuby::String*"
            }.freeze

            private

            def cpp_type(type)
              case type
              in _ if CPP_TYPES.key?(type) then CPP_TYPES.fetch(type)
              in _ if instance?(type) then "#{struct_type(type)}*"
              in _ if proc?(type) then "::BareRuby::Proc"
              in /\A#<Class:.*\?\z/ then "bool"
              in _ if nilable?(type) then "::BareRuby::Nilable<#{cpp_type(non_nil_type(type))}>"
              in /\AU?Int\d+\z/ then "#{type.downcase}_t"
              end
            end

            def return_type(method)
              type = method.return_variable.type
              valueless?(type) ? "void" : cpp_type(type)
            end

            def header_text(lines)
              "#{["#pragma once", "#include <cstdint>", "#include \"nilable.hpp\"", *lines].join("\n")}\n"
            end

            # The type of a nested class is its path, so the classes around it are the shorter paths.
            def enclosing_types(type) = AST::TypeName.enclosing(type)

            # An octal escape ends after three digits, so a digit that follows it is not a part of it.
            def string_literal(bytes)
              characters = bytes.each_byte.map { it.chr.match?(/[ -~&&[^"\\]]/) ? it.chr : format("\\%03o", it) }
              "\"#{characters.join}\""
            end

            def proc?(type) = AST::TypeName.proc?(type)

            def environment_pointer(literal)
              "#{struct_type(environment_type(literal.environment))}*" if literal.environment
            end

            def environment_type(environment) = :"Environment{#{environment.number}}"

            def nilable?(type) = AST::TypeName.nilable?(type)

            def non_nil_type(type) = AST::TypeName.non_nil(type)

            def string?(type) = non_nil_type(type) == :String

            def array?(type) = AST::TypeName.array?(type)

            def element_type(type) = AST::TypeName.element(type)

            def range?(type) = AST::TypeName.range?(type)

            def end_types(type) = AST::TypeName.ends(type)

            def class_value?(type) = AST::TypeName.singleton?(type) && !nilable?(type)

            # The type alone tells which class or module a value is, so it has no C++ value to store or pass.
            # A method whose type is never gives no value either, and a native method without self: has no type for it.
            def valueless?(type) = [nil, :nil, :never].include?(type) || class_value?(type)
          end
        end
      end
    end
  end
end

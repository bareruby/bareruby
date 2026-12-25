# frozen_string_literal: true

require_relative "create_cpp_source/main_source_writer"
require_relative "create_cpp_source/native_headers"
require_relative "create_cpp_source/reachable_code"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          NILABLE_HEADER = <<~CPP
            #pragma once
            namespace BareRuby {
            template <typename T>
            struct Nilable {
              bool present;
              T value;
              template <typename U>
              explicit operator Nilable<U>() const { return {present, value}; }
            };
            }
          CPP

          ARRAY_HEADER = <<~CPP
            #pragma once
            #include <array>
            #include <cstdint>
            namespace BareRuby {
            template <typename T>
            struct Array {
              T* elements;
              int32_t length;
              template <typename Index>
              T* at(Index index) const {
                const auto position = index < 0 ? index + length : index;
                return position >= 0 && position < length ? elements + position : nullptr;
              }
              template <typename Index>
              void store(Index index, T value) {
                T* element = at(index);
                if (element != nullptr) {
                  *element = value;
                }
              }
            };
            template <typename T, int32_t Capacity>
            struct ArrayRegion {
              std::array<T, Capacity> elements;
              Array<T> array;
              Array<T>* assign(const std::array<T, Capacity>& values) {
                elements = values;
                array = {elements.data(), Capacity};
                return &array;
              }
            };
            }
          CPP

          attr_reader :result

          def initialize(bareruby_ast)
            @bareruby_ast = bareruby_ast
          end

          def run
            root = @bareruby_ast.root
            native_headers = NativeHeaders.new(root)
            writer = MainSourceWriter.new(root, ReachableCode.new(root).trace, native_headers)
            @result = { "main.cpp" => writer.source, "nilable.hpp" => NILABLE_HEADER, **native_headers.files }
            @result["objects.hpp"] = writer.objects_header if native_headers.exposed_types.any?
            @result["array.hpp"] = ARRAY_HEADER if writer.arrays?

            self
          end
        end
      end
    end
  end
end

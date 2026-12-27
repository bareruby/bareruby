# frozen_string_literal: true

require_relative "create_cpp_source/main_source_writer"
require_relative "create_cpp_source/moving_header"
require_relative "create_cpp_source/native_headers"
require_relative "create_cpp_source/object_moves"
require_relative "create_cpp_source/reachable_code"
require_relative "create_cpp_source/string_header"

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

          # The parts are empty unless the program moves arrays.
          ARRAY_HEADER = <<~CPP
            #pragma once
            #include <array>
            #include <cstdint>
            %<include>snamespace BareRuby {
            template <typename T>
            struct Array%<base>s {
              T* elements;
              int32_t length;
              template <typename Index>
              T* at(Index index) const {
                const auto position = index < 0 ? index + length : index;
                return position >= 0 && position < length ? elements + position : nullptr;
              }
            };
            template <typename T, int32_t Capacity>
            struct ArrayRegion {
              std::array<T, Capacity> elements;
              Array<T> array;
              Array<T>* assign(const std::array<T, Capacity>& values) {
                elements = values;
                array = {%<record>selements.data(), Capacity};
                return &array;
              }
            };
            %<functions>s}
          CPP

          SYMBOL_TABLE_HEADER = <<~CPP
            #pragma once
            #include <cstdint>
            namespace BareRuby {
            struct SymbolName {
              const char* bytes;
              uint32_t length;
            };
            extern const SymbolName symbol_names[];
            }
          CPP

          # A block or a lambda is the number of its literal in the program, and 0 is nil.
          PROC_HEADER = <<~CPP
            #pragma once
            #include <cstdint>
            namespace BareRuby {
            struct Proc {
              int32_t literal;
              void* environment;
            };
            }
          CPP

          # An exception is a pointer to an object in exception_area, so an exception that is raised again stays the
          # same object. Raising a second exception while one is handled stops the program.
          EXCEPTION_HEADER = <<~CPP
            #pragma once
            #include <cstddef>
            #include <exception>
            #include <new>
            namespace BareRuby {
            alignas(std::max_align_t) inline unsigned char exception_area[256];
            inline std::size_t exception_top = 0;
            inline const void* handled = nullptr;
            template <typename T>
            T* allocate_exception() {
              std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
              if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
              exception_top = start + sizeof(T);
              return new (&exception_area[start]) T{};
            }
            struct Handling {
              const void* outer = handled;
              explicit Handling(const void* exception) { handled = exception; }
              ~Handling() { handled = outer; }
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
            object_moves = ObjectMoves.new(root)
            writer = MainSourceWriter.new(root, ReachableCode.new(root).trace, native_headers, object_moves)
            @result = { "main.cpp" => writer.source, **headers(writer, object_moves), **native_headers.files }
            @result["objects.hpp"] = writer.objects_header if native_headers.exposed_types.any?

            self
          end

          private

          def headers(writer, object_moves)
            { "nilable.hpp" => NILABLE_HEADER, "exception.hpp" => EXCEPTION_HEADER,
              "array.hpp" => (format(ARRAY_HEADER, array_parts(object_moves)) if writer.arrays?),
              "string.hpp" => (STRING_HEADER if writer.strings?),
              "symbol_table.hpp" => (SYMBOL_TABLE_HEADER if writer.symbols?),
              "proc.hpp" => (PROC_HEADER if writer.procs?),
              "moving.hpp" => (MOVING_HEADER if object_moves.any?) }.compact
          end

          def array_parts(object_moves)
            return MOVABLE_ARRAY if object_moves.movable_arrays?

            { include: "", base: "", record: "", functions: "" }
          end
        end
      end
    end
  end
end

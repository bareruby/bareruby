# frozen_string_literal: true

require_relative "create_cpp_source/array_header"
require_relative "create_cpp_source/main_source_writer"
require_relative "create_cpp_source/moving_header"
require_relative "create_cpp_source/native_headers"
require_relative "create_cpp_source/object_moves"
require_relative "create_cpp_source/raising_code"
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
            inline const void* current = nullptr;
            template <typename T>
            T* allocate_exception() {
              std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
              if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
              exception_top = start + sizeof(T);
              return new (&exception_area[start]) T{};
            }
            inline void* allocate_exception_bytes(std::size_t size, std::size_t alignment = 1) {
              std::size_t start = (exception_top + alignment - 1) / alignment * alignment;
              if (start > sizeof(exception_area) || size > sizeof(exception_area) - start) std::terminate();
              exception_top = start + size;
              return &exception_area[start];
            }
            struct Handling {
              const void* outer = handled;
              const void* outer_current = current;
              explicit Handling(const void* exception) { handled = current = exception; }
              ~Handling() { handled = outer; current = outer_current; }
            };
            struct Rescued {
              const void* outer = current;
              Rescued() { current = nullptr; }
              ~Rescued() { current = outer; }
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
            reachable_code = ReachableCode.new(root).trace
            raising_code = RaisingCode.new(root, reachable_code)
            writer = MainSourceWriter.new(root, reachable_code, native_headers, object_moves, raising_code)
            @result = { "main.cpp" => writer.source, **headers(writer, object_moves, raising_code.raises?(root)),
                        **native_headers.files, **objects_headers(writer, native_headers) }

            self
          end

          private

          def headers(writer, object_moves, raising)
            { "nilable.hpp" => NILABLE_HEADER, "exception.hpp" => EXCEPTION_HEADER,
              "array.hpp" => (format(ARRAY_HEADER, array_parts(object_moves)) if writer.arrays?),
              "string.hpp" => (format(STRING_HEADER, string_parts(object_moves)) if writer.strings?),
              "symbol_table.hpp" => (SYMBOL_TABLE_HEADER if writer.symbols?),
              "proc.hpp" => (PROC_HEADER if writer.procs?),
              "moving.hpp" => (moving_header(object_moves, raising) if object_moves.any?) }.compact
          end

          def moving_header(object_moves, raising)
            parts = object_moves.holders.any? ? MOVING_HOLDERS : { holders: "", detaching: "" }
            format(MOVING_HEADER, raising:, **parts)
          end

          def objects_headers(writer, native_headers)
            native_headers.exposed_types.any? ? { "objects.hpp" => writer.objects_header } : {}
          end

          def string_parts(object_moves)
            return MOVABLE_STRING if object_moves.movable?(:String)

            { include: "", base: "", constructors: "", functions: "" }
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

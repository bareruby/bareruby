# frozen_string_literal: true

require_relative "create_cpp_source/array_header"
require_relative "create_cpp_source/call_graph"
require_relative "create_cpp_source/exception_header"
require_relative "create_cpp_source/jump_header"
require_relative "create_cpp_source/leaving_code"
require_relative "create_cpp_source/main_source_writer"
require_relative "create_cpp_source/moving_header"
require_relative "create_cpp_source/native_headers"
require_relative "create_cpp_source/object_moves"
require_relative "create_cpp_source/passing_jump"
require_relative "create_cpp_source/raising_code"
require_relative "create_cpp_source/string_header"
require_relative "create_cpp_source/variable_writes"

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

          attr_reader :result

          def initialize(bareruby_ast)
            @bareruby_ast = bareruby_ast
          end

          def run
            root = @bareruby_ast.root
            native_headers = NativeHeaders.new(root)
            call_graph = CallGraph.new(root)
            object_moves = ObjectMoves.new(call_graph)
            raising_code = RaisingCode.new(root)
            helpers = [native_headers, object_moves, raising_code, VariableWrites.new(call_graph)]
            writer = MainSourceWriter.new(root, helpers)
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
              "jump.hpp" => (JUMP_HEADER if writer.jumps?),
              "moving.hpp" => (moving_header(object_moves, raising) if object_moves.any?) }.compact
          end

          def moving_header(object_moves, raising)
            holders = object_moves.holders.any? ? MOVING_HOLDERS : { holders: "", detaching: "" }
            blocks = { include: "", blocks: "", environments: "" }
            blocks = MOVING_BLOCKS if object_moves.movable_environments.any?
            format(MOVING_HEADER, raising:, **holders, **blocks)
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

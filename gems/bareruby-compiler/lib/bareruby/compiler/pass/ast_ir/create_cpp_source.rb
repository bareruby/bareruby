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

            self
          end
        end
      end
    end
  end
end

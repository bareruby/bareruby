# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "../../ast_ir/create_cpp_source/raising_code"
require_relative "../../ast_ir/create_cpp_source/reachable_code"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the raises that the program can run. The classes of CreateCppSource decide it, because the C++ that
          # moves the objects of exceptions is there only when CreateCppSource finds such a raise.
          class RunningRaises
            def initialize(root)
              @reachable_code = ASTIR::CreateCppSource::ReachableCode.new(root).trace
              @raises = ASTIR::CreateCppSource::RaisingCode.new(root, @reachable_code).raises?(root)
            rescue Compiler::Error
              # CreateCppSource stops with this error too, after PlaceObjects reports its own errors.
              @reachable_code = nil
            end

            def include?(raise_node)
              return true if @reachable_code.nil?

              @raises && (@reachable_code.visited?(raise_node) || failure?(raise_node))
            end

            private

            # The trace visits the node that fails, but not the raise in the definition of its failure.
            def failure?(raise_node) = (raise_node.parent.parent in { kind: :failure })
          end
        end
      end
    end
  end
end

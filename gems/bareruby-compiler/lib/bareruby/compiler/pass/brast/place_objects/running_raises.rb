# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../ast_ir/create_cpp_source/raising_code"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the raises that the program can run. The classes of CreateCppSource decide it, because the C++ that
          # moves the objects of exceptions is there only when CreateCppSource finds such a raise.
          class RunningRaises
            def initialize(root)
              @raises = ASTIR::CreateCppSource::RaisingCode.new(root).raises?(root)
            end

            def include?(raise_node) = @raises && (!raise_node.completes.nil? || failure?(raise_node))

            private

            # The trace visits the node that fails, but not the raise in the definition of its failure.
            def failure?(raise_node) = (raise_node.parent.parent in { kind: :failure })
          end
        end
      end
    end
  end
end

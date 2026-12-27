# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # InferTypes makes a copy of an ensure clause for each way out of a begin or of a rescue clause. EnsurePaths
          # tells which of the copies runs on a way.
          class EnsurePaths
            attr_reader :owner

            def initialize(owner, clauses)
              @owner = owner
              @clauses = clauses
            end

            def normal = @clauses.find { it.kind == :normal }

            # A C++ program takes the first catch clause that fits, so the copy that takes every class is the last.
            def raised(chain_name)
              raised = @clauses.select { it.kind == :exception && inside_chain?(it.source, chain_name) }
              raised.partition { it.exception_class != :current }.flatten
            end

            private

            def inside_chain?(node, chain_name)
              node = node.parent until node.parent.equal?(@owner)
              node.sub_code_block_name == chain_name
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # Methods can call each other in a cycle. An expansion copies the calls in its callee, so expanding the calls
          # of a cycle with branches again in each copy makes a tree that is too large to compile. CallCycles keeps a
          # call of such a cycle only when expanding it would close a cycle of expanded calls.
          class CallCycles
            # The later calls wait for the expansion of other calls, so they are the first ones to keep.
            def initialize(expandable, later)
              @writers = [*expandable, *later].to_h { [it, writer(it)] }.compare_by_identity
              @reached = {}.compare_by_identity
              @expanded = {}
            end

            def kept_calls
              calls = @writers.keys.select { reached(it.callee).key?(@writers[it]) }
              calls.select { |call| branches?(calls.select { together?(it, call) }) }.reject { expand?(it) }
            end

            private

            def writer(node) = node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }

            def together?(call, other)
              reached(call.callee).key?(other.callee) && reached(other.callee).key?(call.callee)
            end

            # A cycle has no branch when each method has one call of the cycle. A block can run at several places of its
            # callee, so a call in a block has several copies. They stay few while the cycle has only two methods.
            def branches?(calls)
              size = calls.map { @writers[it] }.uniq.size
              calls.size > size || (size > 2 && calls.any? { in_block?(it) })
            end

            def in_block?(call)
              call.each_ancestor.take_while { !it.equal?(@writers[call]) }.any?(&:block_literal?)
            end

            # The definitions that InferTypes copies from one method have the same span.
            def expand?(call)
              writer = @writers[call].span
              callee = call.callee.span
              return false if expanded_from?(callee, writer)

              @expanded[writer] = [*@expanded[writer], callee].uniq
              true
            end

            def expanded_from?(writer, callee)
              writer == callee || @expanded.fetch(writer, []).any? { expanded_from?(it, callee) }
            end

            def reached(definition)
              @reached[definition] ||= begin
                found = {}.compare_by_identity
                waiting = callees(definition)
                while (callee = waiting.pop)
                  waiting.concat(callees(callee)) unless found.key?(callee)
                  found[callee] = true
                end
                found
              end
            end

            def callees(definition)
              @callees ||= @writers.keys.group_by { @writers[it] }.compare_by_identity
              @callees.fetch(definition, []).map(&:callee)
            end
          end
        end
      end
    end
  end
end

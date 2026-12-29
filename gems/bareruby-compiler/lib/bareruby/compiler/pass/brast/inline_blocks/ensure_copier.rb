# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # An ensure clause has a copy for each way out of its begin, and the way starts at a source and goes on to a
          # target. EnsureCopier makes the copies for the ways that the literals copied by an expansion add.
          class EnsureCopier
            JUMPS = [AST::BreakNode, AST::NextNode, AST::ReturnNode].freeze

            def initialize(call, statements, removed, literal_pairs)
              @block = call.block.after
              @trees = [call.each_ancestor.to_a.last, statements]
              @removed = removed
              @literal_pairs = literal_pairs
            end

            def copy
              waiting = placed_pairs
              waiting.concat(copy_ensures(*waiting.shift)) until waiting.empty?
              delete_unused
            end

            private

            def placed_pairs
              @literal_pairs.select { |literal, copy| @removed.include?(literal) && in_tree?(copy) }
            end

            # The inner clauses come first so that the copies of the clauses around them have their copies too.
            def copy_ensures(literal, copy)
              passed = ensures.select { passed?(it, literal) }
              @ensures = nil if passed.any?
              passed.reverse.flat_map { copy_ensure(it, copy) }
            end

            # A jump written in a literal goes to that literal and never to a copy of it.
            def passed?(ensure_node, literal)
              ensure_node.target.equal?(literal) && JUMPS.none? { ensure_node.source.is_a?(it) }
            end

            def copy_ensure(ensure_node, target)
              copy = ensure_node.duplicate
              copy.target = target
              ensure_node.insert_before(copy)
              literals = nodes(ensure_node).zip(nodes(copy)).select { |node, _| node.block_literal? }
              @literal_pairs.concat(literals)
              literals
            end

            def delete_unused
              until (unused = ensures.select { @removed.include?(it.target) }).empty?
                @removed.concat(unused.flat_map { nodes(it) }.select(&:block_literal?))
                unused.each(&:delete)
                @ensures = nil
              end
            end

            def ensures
              @ensures ||= @trees.flat_map { nodes(it) }.grep(AST::EnsureNode).reject { it.inside?(@block) }
            end

            def in_tree?(node) = @trees.any? { node.inside?(it) }

            def nodes(node) = [node, *node.each_descendant]
          end
        end
      end
    end
  end
end

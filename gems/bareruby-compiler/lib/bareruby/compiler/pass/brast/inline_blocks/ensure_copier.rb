# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../captured_variables"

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
              waiting = placed_pairs.map { |pair| [:target, node_table([pair])] }
              waiting.concat(copy_ensures(*waiting.shift)) until waiting.empty?
              delete_unused
            end

            private

            def placed_pairs
              @literal_pairs.select { |literal, copy| @removed.include?(literal) && in_tree?(copy) }
            end

            # The inner clauses come first so that the copies of the clauses around them have their copies too.
            def copy_ensures(field, copies)
              passed = ensures.select { passed?(it, field, copies) }
              @ensures = nil if passed.any?
              passed.reverse.flat_map { copy_ensure(it, field, copies) }
            end

            def passed?(ensure_node, field, copies)
              return copies.key?(ensure_node.source) && !copies.key?(ensure_node) if field == :source

              # A jump written in a literal goes to that literal and never to a copy of it.
              copies.key?(ensure_node.target) && JUMPS.none? { ensure_node.source.is_a?(it) }
            end

            def copy_ensure(ensure_node, field, copies)
              copy = ensure_node.duplicate
              copy.public_send(:"#{field}=", copies.fetch(ensure_node.public_send(field)))
              ensure_node.insert_before(copy)
              pairs = nodes(ensure_node).zip(nodes(copy))
              copy_variables(ensure_node, pairs)
              literals = pairs.select { |node, _| node.block_literal? }
              @literal_pairs.concat(literals)
              [[:target, node_table(literals)], [:source, node_table(pairs)]]
            end

            def copy_variables(ensure_node, pairs)
              copies = node_table(environment_variables(ensure_node).map { [it, it.duplicate] })
              copies.each { |variable, copy| variable.insert_after(copy) }
              pairs.map(&:last).each { it.redirect_references(copies) }
            end

            # The calls expanded in the clause keep their variables in the scope around the clause, and a variable that
            # a literal captures belongs to one environment.
            def environment_variables(ensure_node)
              captures = CapturedVariables.new(ensure_node)
              listed = captures.environments.flat_map(&:variables)
              captures.variables.select { listed.include?(it) && !it.inside?(ensure_node) }
            end

            def delete_unused
              until (unused = ensures.select { unused?(it) }).empty?
                @removed.concat(unused.flat_map { nodes(it) }.select(&:block_literal?))
                [*unused.flat_map { environment_variables(it) }.uniq, *unused].each(&:delete)
                @ensures = nil
              end
            end

            # A clause that InferTypes never entered has no source.
            def unused?(ensure_node)
              source = ensure_node.source
              @removed.include?(ensure_node.target) || !(source.nil? || in_tree?(source))
            end

            def ensures
              @ensures ||= @trees.flat_map { nodes(it) }.grep(AST::EnsureNode).reject { it.inside?(@block) }
            end

            def in_tree?(node) = @trees.any? { node.inside?(it) }

            def node_table(pairs) = pairs.to_h.compare_by_identity

            def nodes(node) = [node, *node.each_descendant]
          end
        end
      end
    end
  end
end

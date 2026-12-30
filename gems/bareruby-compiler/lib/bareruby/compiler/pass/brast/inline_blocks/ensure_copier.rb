# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../captured_variables"
require_relative "possible_ways"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # An ensure clause has a copy for each way out of its begin, and the way starts at a source and goes on to a
          # target. EnsureCopier makes the copies for the ways that the literals copied by an expansion add.
          class EnsureCopier
            JUMPS = [AST::BreakNode, AST::NextNode, AST::ReturnNode].freeze

            def initialize(call, removed, literal_pairs)
              @block = call.block.after
              @root = call.each_ancestor.to_a.last
              @removed = removed
              @literal_pairs = literal_pairs
              @possible_ways = PossibleWays.new(literal_pairs)
              @waiting = placed_pairs.map { |pair| node_table([pair]) }
            end

            def copy
              restore_targets(ensures, @literal_pairs)
              copy_ways_to(@waiting.shift) until @waiting.empty?
              delete_unused
            end

            private

            # A call or a yield in a copied literal can end any copy of that literal, but duplicate made the clauses
            # in it name only the copy around them. They get the original back to be copied for the other copies too.
            def restore_targets(ensure_nodes, literal_pairs)
              originals = node_table(literal_pairs.map(&:reverse))
              ensure_nodes.reject { jump?(it) }.each { it.target = originals.fetch(it.target, it.target) }
            end

            # A jump written in a literal goes to that literal and never to a copy of it.
            def jump?(ensure_node) = JUMPS.any? { ensure_node.source.is_a?(it) }

            def placed_pairs = @literal_pairs.select { |_, copy| in_tree?(copy) }

            # A way enters the clauses around a clause after it, and those come later in the tree. The last clauses come
            # first here so that the copy of a clause finds every way on from it.
            def copy_ways_to(literals)
              passed = ensures.select { goes_to?(it, literals) }
              @ensures = nil if passed.any?
              passed.reverse_each { copy_ensure(it, :target, literals) }
            end

            def goes_to?(ensure_node, literals)
              literals.key?(ensure_node.target) && !jump?(ensure_node) &&
                way?(ensure_node, literals.fetch(ensure_node.target))
            end

            # InferTypes already found the way when the clause is in the target.
            def way?(ensure_node, target)
              return true if ensure_node.inside?(target)

              @possible_ways.include?(ensure_node.source, target)
            end

            def copy_ensure(ensure_node, field, copies)
              copy = ensure_node.duplicate
              copy.public_send(:"#{field}=", copies.fetch(ensure_node.public_send(field)))
              ensure_node.insert_before(copy)
              pairs = nodes(ensure_node).zip(nodes(copy))
              copy_variables(ensure_node, pairs)
              add_literals(pairs)
              copy_ways_from(ensure_node, node_table(pairs))
            end

            def add_literals(pairs)
              literals = pairs.select { |node, _| node.block_literal? }
              restore_targets(pairs.map(&:last).grep(AST::EnsureNode), literals)
              @literal_pairs.concat(literals)
              @possible_ways.add(literals) if literals.any?
              @waiting << node_table(literals)
            end

            # The next clause to copy can be around this one, and its copy has to hold these ways too.
            def copy_ways_from(ensure_node, copies)
              passed = clauses_around(ensure_node).select { copies.key?(it.source) }
              passed.reverse_each { copy_ensure(it, :source, copies) }
            end

            def clauses_around(ensure_node)
              ensure_node.each_ancestor.flat_map do |node|
                case node
                when AST::BeginNode then node.ensure_clause.to_a
                when AST::RescueNode then node.ensure_clauses.to_a
                else []
                end
              end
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
              @originals = node_table(@literal_pairs)
              until (unused = ensures.select { unused?(it) }).empty?
                @removed.concat(unused.flat_map { nodes(it) }.select(&:block_literal?))
                [*unused.flat_map { environment_variables(it) }.uniq, *unused].each(&:delete)
                @ensures = nil
              end
            end

            # A clause that InferTypes never entered has no source.
            def unused?(ensure_node)
              source = ensure_node.source
              return true if @removed.include?(ensure_node.target) || !(source.nil? || in_tree?(source))

              # An original in the callee stays in the tree, but there may be no way to it from a clause in its copy.
              @originals.key?(ensure_node.target) && !jump?(ensure_node) && !way?(ensure_node, ensure_node.target)
            end

            def ensures
              @ensures ||= nodes(@root).grep(AST::EnsureNode).reject { it.inside?(@block) }
            end

            def in_tree?(node) = node.inside?(@root)

            def node_table(pairs) = pairs.to_h.compare_by_identity

            def nodes(node) = [node, *node.each_descendant]
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Tells whether two copies of an ensure clause run the same C++ code. The types and the regions in the copies
          # differ when a variable has another value on the other way.
          class ClauseComparison
            def initialize(clause, other)
              @pairs = {}.compare_by_identity
              @same = same_chains?(clause, other) && @pairs.all? { |node, paired| same_references?(node, paired) }
            end

            def same? = @same

            private

            def same_chains?(node, other)
              node.sub_code_blocks.all? do |name, terminal|
                nodes = terminal.to_a
                others = other.sub_code_blocks.fetch(name).to_a
                nodes.size == others.size && nodes.zip(others).all? { |pair| same_nodes?(*pair) }
              end
            end

            def same_nodes?(node, other)
              return false unless node.instance_of?(other.class)

              @pairs[node] = other
              names = node.class.field_names - node.class.reference_names
              names.all? { node.public_send(it) == other.public_send(it) } && same_chains?(node, other)
            end

            # A node in one copy stands for the node at its place in the other copy.
            def same_references?(node, other)
              node.class.reference_names.all? do |name|
                references = [*node.public_send(name)]
                others = [*other.public_send(name)]
                references.size == others.size &&
                  references.zip(others).all? { |one, paired| @pairs.fetch(one, one).equal?(paired) }
              end
            end
          end
        end
      end
    end
  end
end

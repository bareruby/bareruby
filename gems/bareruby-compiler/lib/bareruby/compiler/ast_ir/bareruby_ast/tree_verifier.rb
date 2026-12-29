# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class TreeVerifier
          class Error < StandardError; end

          def initialize(root)
            @root = root
          end

          def verify
            verify_chains(@root)
            @root.each_descendant { verify_references(it) }
            nil
          end

          private

          def verify_chains(owner)
            owner.sub_code_blocks.each do |name, terminal_node|
              linked_nodes(name, terminal_node).each { verify_place(owner, name, it) }
              terminal_node.each { verify_chains(it) }
            end
          end

          # each trusts the links and would not end in a chain that never returns to its terminal node.
          def linked_nodes(name, terminal_node)
            nodes = {}.compare_by_identity
            node = terminal_node
            until node.nil? || nodes.key?(node)
              nodes[node] = true
              node = node.after
            end
            raise Error, "the chain of #{name} does not return to its terminal node" unless node.equal?(terminal_node)

            nodes.keys
          end

          def verify_place(owner, name, node)
            raise Error, "a node in #{name} points to another parent" unless node.parent.equal?(owner)
            raise Error, "a node in #{name} has another name" unless node.sub_code_block_name == name
            raise Error, "a node in #{name} is not before the next one" unless node.after.before.equal?(node)
          end

          def verify_references(node)
            raise Error, "a reference leaves the tree" unless node.references.all? { it.inside?(@root) }
          end
        end
      end
    end
  end
end

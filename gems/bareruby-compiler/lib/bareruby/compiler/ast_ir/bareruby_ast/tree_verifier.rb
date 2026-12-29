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
              linked_nodes(owner, name, terminal_node).each { verify_place(owner, name, it) }
              terminal_node.each { verify_chains(it) }
            end
          end

          # each trusts the links and would not end in a chain that never returns to its terminal node.
          def linked_nodes(owner, name, terminal_node)
            nodes = {}.compare_by_identity
            node = terminal_node
            until node.nil? || nodes.key?(node)
              nodes[node] = true
              node = node.after
            end
            return nodes.keys if node.equal?(terminal_node)

            raise Error, "V1: the chain in #{name} of #{describe(owner)} does not return to its terminal node"
          end

          def verify_place(owner, name, node)
            problem = place_problem(owner, name, node)
            raise Error, "V1: #{describe(node)} in #{name} of #{describe(owner)} #{problem}" if problem
          end

          def place_problem(owner, name, node)
            return "points to another parent" unless node.parent.equal?(owner)
            return "has the name of another sub code block" unless node.sub_code_block_name == name

            "is followed by a node that does not point back" unless node.after.before.equal?(node)
          end

          def verify_references(node)
            outside = node.references.find { !it.inside?(@root) }
            return unless outside

            name = node.class.reference_names.find { [node.public_send(it)].flatten.include?(outside) }
            raise Error, "V2: #{name} of #{describe(node)} points to #{describe(outside)} outside the tree"
          end

          # The inspect of a node goes through the whole tree and takes minutes.
          def describe(node)
            class_name = node.class.name.split("::").last
            node.span ? "#{class_name} at line #{node.span.start_line}" : class_name
          end
        end
      end
    end
  end
end

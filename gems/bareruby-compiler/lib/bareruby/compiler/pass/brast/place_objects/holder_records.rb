# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the nodes that store an object which a method, a block, or a lambda moves to its caller. When the
          # move comes, no variable may lead to the object that keeps the moved one, so the store has to record it.
          class HolderRecords
            def initialize(root, references, moved)
              @root = root
              @references = references
              @moved = moved
            end

            def mark
              mark_stores(@root)
              nil
            end

            private

            def mark_stores(node)
              case node
              when Compiler::ASTIR::BareRubyAST::WriteNode, Compiler::ASTIR::BareRubyAST::OrWriteNode,
                   Compiler::ASTIR::BareRubyAST::AndWriteNode
                mark_target(node.target.after, last_value(node.value))
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode
                mark_store(node, last_value(node.arguments)) if node.name == :array_store
              end
              node.sub_code_blocks.each_value { |terminal| nodes(terminal).each { mark_stores(it) } }
            end

            # Every move starts from the global variables, the class variables, and the constants, so a store in one of
            # them needs no record.
            def mark_target(target, objects)
              mark_store(target, objects) if target.is_a?(Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode)
            end

            def mark_store(node, objects)
              node.records_holder = objects.any? { @moved.key?(it) }
            end

            def last_value(terminal) = terminal.after.terminal? ? [] : @references.value(terminal.before)

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end
          end
        end
      end
    end
  end
end

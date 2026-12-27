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
            WRITING_NODES = [
              Compiler::ASTIR::BareRubyAST::WriteNode,
              Compiler::ASTIR::BareRubyAST::OrWriteNode,
              Compiler::ASTIR::BareRubyAST::AndWriteNode
            ].freeze

            def initialize(root, references, moved)
              @root = root
              @references = references
              @moved = moved
              @captured = {}.compare_by_identity
              @given = {}.compare_by_identity
            end

            def mark
              find_variables(@root)
              mark_stores(@root)
              nil
            end

            private

            # An environment takes the values that the parameters and self already have. The other variables take their
            # values after it.
            def find_variables(node)
              case node
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode then node.variables.each { @captured[it] = true }
              when Compiler::ASTIR::BareRubyAST::ParameterNode then @given[node.variable] = true
              when Compiler::ASTIR::BareRubyAST::VariableDefinitionNode then @given[node] = true if node.name == :self
              end
              node.sub_code_blocks.each_value { |terminal| nodes(terminal).each { find_variables(it) } }
            end

            def mark_stores(node)
              store = store_node(node)
              store.records_holder = stored_objects(node).any? { @moved.key?(it) } if store
              node.sub_code_blocks.each_value { |terminal| nodes(terminal).each { mark_stores(it) } }
            end

            def store_node(node)
              case node
              when *WRITING_NODES then recorded_target(node.target.after)
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then node if node.name == :array_store
              when Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
                   Compiler::ASTIR::BareRubyAST::EnvironmentNode
                node
              end
            end

            # Every move starts from the global variables, the class variables, and the constants, so a store in one of
            # them needs no record.
            def recorded_target(target)
              case target
              when Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode then target
              when Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode then target if @captured.key?(target.variable)
              end
            end

            def stored_objects(node)
              case node
              when *WRITING_NODES then last_value(node.value)
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then last_value(node.arguments)
              when Compiler::ASTIR::BareRubyAST::ArrayNode then nodes(node.elements).flat_map { @references.value(it) }
              when Compiler::ASTIR::BareRubyAST::RangeNode then last_value(node.left) + last_value(node.right)
              when Compiler::ASTIR::BareRubyAST::EnvironmentNode then captured_objects(node)
              end
            end

            def captured_objects(environment)
              given = environment.variables.select { @given.key?(it) }
              [*given.flat_map { @references.objects_of(it) }, *environment.outer]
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

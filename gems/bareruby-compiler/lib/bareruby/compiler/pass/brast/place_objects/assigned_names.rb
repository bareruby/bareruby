# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds the names of the variables that a node can assign, itself or through the methods and the blocks that
          # it calls. The name of an element of an array is :element.
          class AssignedNames
            # The calls in running have not started their methods yet.
            def of(node, running)
              names = {}
              visited = running.to_h { [it, true] }.compare_by_identity
              collect(node, names, visited)
              names.keys
            end

            private

            def collect(node, names, visited)
              name = assigned_name(node)
              names[name] = true if name
              called(node).each { enter(it, names, visited) } unless visited.key?(node)
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child, names, visited) unless child.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                  child = child.after
                end
              end
            end

            def enter(definition, names, visited)
              return if visited.key?(definition)

              visited[definition] = true
              collect(definition.body.after, names, visited) unless definition.body.after.terminal?
            end

            def assigned_name(node)
              case node
              when Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode,
                   Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode,
                   Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode, Compiler::ASTIR::BareRubyAST::ConstantTargetNode
                node.name
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then node.name == :array_store ? :element : nil
              end
            end

            def called(node)
              case node
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                [node.callee, node.nil_callee].compact
              when Compiler::ASTIR::BareRubyAST::SuperNode, Compiler::ASTIR::BareRubyAST::NewInstanceNode
                [node.callee].compact
              when Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
                node.callees || []
              else []
              end
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds what a node can write in the objects that exist before it, itself or through what it calls.
          # AssignedNames cannot tell those writes from the ones that initialize does in a new object, because it keeps
          # only the names.
          class PossibleWrites
            def initialize(references, node)
              @references = references
              @fields = {}
              @visited = { true => {}.compare_by_identity, false => {}.compare_by_identity }
              collect(node, false)
            end

            def field?(objects, name) = replaces?(objects, name) || written?(objects, name, false)

            # An assignment by ||= writes only where no object is.
            def replaces?(objects, name) = written?(objects, name, true)

            private

            def written?(objects, name, replacing)
              written = @fields.fetch([name, replacing], {})
              objects.any? { written.key?(it) }
            end

            # The self of the node is an object that new just created when created is true.
            def collect(node, created)
              add(node) unless created
              called(node).each { enter(it, creates?(node, created)) }
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child, created) unless child.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                  child = child.after
                end
              end
            end

            def enter(definition, created)
              visited = @visited.fetch(created)
              return if visited.key?(definition)

              visited[definition] = true
              collect(definition, created)
            end

            def add(target)
              return unless target.is_a?(Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode)

              objects = (@fields[[target.name, !fills?(target)]] ||= {}.compare_by_identity)
              @references.keepers(target).each { objects[it] = true }
            end

            # DesugarBareRubyAST turns @a ||= b into @a || (@a = b).
            def fills?(target)
              write = target.parent
              return false unless write.sub_code_block_name == :right

              junction = write.parent
              junction.is_a?(Compiler::ASTIR::BareRubyAST::OrNode) && (junction.left.before in { name: ^(target.name) })
            end

            # Whether the self of what the node calls is an object that new just created.
            def creates?(node, created)
              node.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode) || (created && calls_self?(node))
            end

            def calls_self?(node)
              return true if node.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode)
              return false unless node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode)

              receiver = node.receiver.after
              receiver.terminal? || (receiver in { variable: { name: :self } })
            end

            def called(node)
              case node
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                [node.callee, node.nil_callee].compact
              when Compiler::ASTIR::BareRubyAST::SuperNode, Compiler::ASTIR::BareRubyAST::NewInstanceNode,
                   Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::FailureNode
                [node.callee].compact
              else []
              end
            end
          end
        end
      end
    end
  end
end

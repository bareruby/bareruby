# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          class CallExpander
            def initialize(call)
              @call = call
              @definition = call.callee.duplicate
              @scope = call.parent
              @scope = @scope.parent until @scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)
            end

            def expand
              replace_yields
              statements = new_statements
              statements.body.insert_before(write(callee_scope.variables.after, receiver_values))
              move_chain(callee_scope.body, statements.body)
              move_variables
              forget_block
              statements
            end

            private

            def callee_scope = @definition.body.after

            def new_statements = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span: @call.span)

            def write(variable, values)
              write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span: @call.span)
              write.target.insert_before(
                Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span: @call.span, variable:)
              )
              values.each { write.value.insert_before(it) }
              write
            end

            def receiver_values
              return [read(enclosing_self)] if @call.receiver.after.terminal?

              detach_chain(@call.receiver)
            end

            def enclosing_self
              scope = @call.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            def read(variable)
              read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span: @call.span, variable:)
              read.type = variable.type
              read
            end

            def replace_yields
              yields(callee_scope.body).each { it.replace(block_body) }
              nil
            end

            def block_body
              statements = new_statements
              move_chain(@call.block.after.duplicate.body.after.body, statements.body)
              return statements unless statements.body.after.terminal?

              statements.body.insert_before(Compiler::ASTIR::BareRubyAST::NilNode.new(span: @call.span))
              statements
            end

            def move_variables
              unused = unused_variables
              detach_chain(callee_scope.variables).each do |variable|
                @scope.variables.insert_before(variable) unless unused.any? { it.equal?(variable) }
              end
            end

            def unused_variables
              parameter = @definition.block_parameter.after
              parameter.terminal? ? [@definition.return_variable] : [@definition.return_variable, parameter.variable]
            end

            def forget_block
              block = @call.block.after
              yields(@call.callee.body).each do |yield_node|
                yield_node.callees = yield_node.callees.reject { it.equal?(block) }
              end
            end

            def yields(terminal)
              nodes = []
              each_child(terminal) do |child|
                nodes << child if child.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode)
                child.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
                     .each { nodes.concat(yields(it)) }
              end
              nodes
            end

            def each_child(terminal)
              child = terminal.after
              until child.terminal?
                following = child.after
                yield child
                child = following
              end
            end

            def detach_chain(terminal)
              nodes = []
              each_child(terminal) { nodes << it.detach }
              nodes
            end

            def move_chain(from_terminal, to_terminal)
              detach_chain(from_terminal).each { to_terminal.insert_before(it) }
              nil
            end
          end
        end
      end
    end
  end
end

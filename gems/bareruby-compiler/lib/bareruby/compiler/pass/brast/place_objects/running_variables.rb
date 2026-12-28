# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Gives each return and each break that leaves a block a variable of the place that it goes to. The block
          # captures the variable, which tells one run of that place from another and tells whether that run has ended.
          class RunningVariables
            NAME = :running
            FRAMES = [
              Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode
            ].freeze

            def initialize(root)
              @root = root
              @variables = {}.compare_by_identity
            end

            def add
              jumps(@root).each { it.running_variable = variable(it) if leaves_block?(it) }
              self
            end

            private

            def jumps(node)
              nodes = node.sub_code_blocks.each_value.flat_map { chain(it) }
              found = nodes.select do |child|
                child.is_a?(Compiler::ASTIR::BareRubyAST::ReturnNode) ||
                  child.is_a?(Compiler::ASTIR::BareRubyAST::BreakNode)
              end
              [*found, *nodes.flat_map { jumps(it) }]
            end

            def leaves_block?(jump)
              frame = frame(jump.parent)
              return jump.target.equal?(frame) && taken_by_call?(frame) if broken?(jump)

              frame.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) && !jump.target.equal?(frame)
            end

            # A break from a block ends the call that takes the block, and one from a lambda ends the lambda.
            def taken_by_call?(frame)
              frame.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) &&
                !(frame.parent in { callee: { kind: :builtin_def, name: :proc | :lambda } })
            end

            def variable(jump)
              return @variables[jump.target || program(jump)] ||= return_variable(jump) unless broken?(jump)

              @variables[jump.target] ||= break_variable(jump)
            end

            def broken?(jump) = jump.is_a?(Compiler::ASTIR::BareRubyAST::BreakNode)

            def return_variable(jump)
              target = jump.target || program(jump)
              scope = target.is_a?(Compiler::ASTIR::BareRubyAST::ProgramNode) ? target.scope : target.body
              add_variable(scope.after, jump)
            end

            # A block that runs later may outlive the call that took it while the scope around the call goes on, so
            # every run of the call has a variable of its own.
            def break_variable(jump)
              call = jump.target.parent
              variable = add_variable(scope(call), jump)
              wrap(call, variable) unless jump.failures.after.terminal?
              variable
            end

            def wrap(call, variable)
              statements = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span: call.span)
              statements.type = call.type
              call.replace(statements)
              environment = Compiler::ASTIR::BareRubyAST::EnvironmentNode.new(span: call.span, variables: [variable])
              [environment, call].each { statements.body.insert_before(it) }
            end

            def add_variable(scope, jump)
              variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: jump.span, name: NAME)
              variable.type = :Bool
              scope.variables.insert_before(variable)
              variable
            end

            def scope(node)
              node = node.parent until node.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)
              node
            end

            def program(node)
              node = node.parent until node.is_a?(Compiler::ASTIR::BareRubyAST::ProgramNode)
              node
            end

            def frame(node)
              node = node.parent until node.nil? || FRAMES.any? { node.is_a?(it) }
              node
            end

            def chain(terminal)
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

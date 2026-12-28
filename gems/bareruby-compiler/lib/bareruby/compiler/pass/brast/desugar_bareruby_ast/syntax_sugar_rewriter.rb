# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class DesugarBareRubyAST
          # SyntaxSugarRewriter stays one class instead of one per rule, so it grows with each rule of the syntax sugar.
          class SyntaxSugarRewriter # rubocop:disable Metrics/ClassLength
            def initialize(root)
              @root = root
            end

            def rewrite
              rewrite_children(@root) { conditionals(it) }
              rewrite_children(@root) { rescue_modifier(it) }
              rewrite_children(@root) { inheritance(it) }
              rewrite_children(@root) { attribute_write(it) }
              rewrite_children(@root) { operator_write(it) }
              rewrite_children(@root) { logical_write(it) }
              nil
            end

            private

            # The sub code blocks come from deconstruct_keys instead of one case per node class,
            # so that a new node class does not need a change here.
            def rewrite_children(node, &rule)
              terminals = node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
              terminals.each do |terminal|
                child = terminal.after
                until child.terminal?
                  rewrite_children(child, &rule)
                  rewritten = rule.call(child)
                  child.replace(rewritten) unless rewritten.equal?(child)
                  child = rewritten.after
                end
              end
            end

            def conditionals(node)
              case node
              in Compiler::ASTIR::BareRubyAST::UnlessNode[span:, predicate:, statements:, else_clause:]
                if_node = Compiler::ASTIR::BareRubyAST::IfNode.new(span:)
                move_chain(predicate, if_node.predicate)
                move_chain(else_clause, if_node.statements)
                move_chain(statements, if_node.subsequent)
                if_node
              else node
              end
            end

            def rescue_modifier(node)
              return node unless node.is_a?(Compiler::ASTIR::BareRubyAST::RescueModifierNode)

              node => { span:, expression:, rescue_expression: }
              begin_node = Compiler::ASTIR::BareRubyAST::BeginNode.new(span:, else_present: false)
              rescue_node = Compiler::ASTIR::BareRubyAST::RescueNode.new(span:, variable: nil)
              move_chain(expression, begin_node.statements)
              move_chain(rescue_expression, rescue_node.statements)
              begin_node.rescue_clauses.insert_before(rescue_node)
              replacements = { node => begin_node }.compare_by_identity
              rewrite_children(rescue_node) { |child| child.tap { it.redirect_references(replacements) } }
              begin_node
            end

            def inheritance(node)
              return node unless node in Compiler::ASTIR::BareRubyAST::ClassNode[span:, superclass:, body:]
              return node if superclass.after.terminal?

              call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :include, safe_navigation: false,
                                                                forwarding: false, attribute_write: false)
              argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(superclass, argument.value)
              call.arguments.insert_before(argument)
              body.after.body.insert_after(call)
              node
            end

            # rubocop:disable-next Metrics/MethodLength -- one case builds the call for each kind of target of an assignment
            def attribute_write(node)
              return node unless node in Compiler::ASTIR::BareRubyAST::WriteNode[span:, target:, value:]

              case target.after
              in Compiler::ASTIR::BareRubyAST::AttributeTargetNode[name:, safe_navigation:, receiver:]
                call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :"#{name}=", safe_navigation:,
                                                                  forwarding: false, attribute_write: true)
              in Compiler::ASTIR::BareRubyAST::IndexTargetNode[receiver:, arguments:]
                call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :[]=, safe_navigation: false,
                                                                  forwarding: false, attribute_write: true)
                move_chain(arguments, call.arguments)
              else return node
              end
              move_chain(receiver, call.receiver)
              argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(value, argument.value)
              call.arguments.insert_before(argument)
              call
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method rewrites every kind of target of an operator assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method rewrites every kind of target of an operator assignment
            def operator_write(node)
              return node unless node.is_a?(Compiler::ASTIR::BareRubyAST::OperatorWriteNode)

              node => { span:, target:, binary_operator:, value: }

              target_node = target.after
              operation = Compiler::ASTIR::BareRubyAST::CallNode.new(
                span:, name: binary_operator, safe_navigation: false, forwarding: false, attribute_write: false
              )
              argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(value, argument.value)
              operation.arguments.insert_before(argument)
              unless target_node in Compiler::ASTIR::BareRubyAST::AttributeTargetNode |
                                    Compiler::ASTIR::BareRubyAST::IndexTargetNode
                operation.receiver.insert_before(variable_read(target_node))
                write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
                write.target.insert_before(target_node.detach)
                write.value.insert_before(operation)
                return write
              end

              statements = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span:)
              receiver_write, receiver_variable = temporary(node, target_node.receiver)
              statements.body.insert_before(receiver_write)
              index = target_node.is_a?(Compiler::ASTIR::BareRubyAST::IndexTargetNode)
              index_variables = []
              if index
                index_argument = target_node.arguments.after
                until index_argument.terminal?
                  index_write, index_variable = temporary(node, index_argument.value)
                  statements.body.insert_before(index_write)
                  index_variables << [index_argument.name, index_variable]
                  index_argument = index_argument.after
                end
              end
              reader_name = index ? :[] : target_node.name
              safe_navigation = !index && target_node.safe_navigation
              reader = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: reader_name, safe_navigation: false,
                                                                  forwarding: false, attribute_write: false)
              writer = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :"#{reader_name}=", safe_navigation:,
                                                                  forwarding: false, attribute_write: true)
              [reader, writer].each do |call|
                receiver_read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:,
                                                                                        variable: receiver_variable)
                call.receiver.insert_before(receiver_read)
                index_variables.each do |name, variable|
                  index_read = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name:)
                  variable_read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
                  index_read.value.insert_before(variable_read)
                  call.arguments.insert_before(index_read)
                end
              end
              operation.receiver.insert_before(reader)
              written = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              written.value.insert_before(operation)
              writer.arguments.insert_before(written)
              statements.body.insert_before(writer)
              statements
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method rewrites every kind of target of a logical assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method rewrites every kind of target of a logical assignment
            def logical_write(node)
              return node unless node in Compiler::ASTIR::BareRubyAST::OrWriteNode | Compiler::ASTIR::BareRubyAST::AndWriteNode

              node => { span:, target:, value: }
              target_node = target.after
              return node if target_node in Compiler::ASTIR::BareRubyAST::ConstantTargetNode |
                                            Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode

              or_write = node.is_a?(Compiler::ASTIR::BareRubyAST::OrWriteNode)
              junction = or_write ? Compiler::ASTIR::BareRubyAST::OrNode.new(span:) : Compiler::ASTIR::BareRubyAST::AndNode.new(span:)
              unless target_node in Compiler::ASTIR::BareRubyAST::AttributeTargetNode |
                                    Compiler::ASTIR::BareRubyAST::IndexTargetNode
                junction.left.insert_before(variable_read(target_node))
                write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
                write.target.insert_before(target_node.detach)
                move_chain(value, write.value)
                junction.right.insert_before(write)
                return junction
              end

              statements = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span:)
              receiver_write, receiver_variable = temporary(node, target_node.receiver)
              statements.body.insert_before(receiver_write)
              index = target_node.is_a?(Compiler::ASTIR::BareRubyAST::IndexTargetNode)
              index_variables = []
              if index
                index_argument = target_node.arguments.after
                until index_argument.terminal?
                  index_write, index_variable = temporary(node, index_argument.value)
                  statements.body.insert_before(index_write)
                  index_variables << [index_argument.name, index_variable]
                  index_argument = index_argument.after
                end
              end
              reader_name = index ? :[] : target_node.name
              safe_navigation = !index && target_node.safe_navigation
              reader = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: reader_name, safe_navigation:,
                                                                  forwarding: false, attribute_write: false)
              writer = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name: :"#{reader_name}=", safe_navigation:,
                                                                  forwarding: false, attribute_write: true)
              [reader, writer].each do |call|
                receiver_read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:,
                                                                                        variable: receiver_variable)
                call.receiver.insert_before(receiver_read)
                index_variables.each do |name, variable|
                  index_read = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name:)
                  variable_read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
                  index_read.value.insert_before(variable_read)
                  call.arguments.insert_before(index_read)
                end
              end
              written = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: nil)
              move_chain(value, written.value)
              writer.arguments.insert_before(written)
              junction.left.insert_before(reader)
              junction.right.insert_before(writer)
              statements.body.insert_before(junction)
              statements
            end

            # rubocop:disable-next Metrics/MethodLength -- one case builds the read for each kind of variable
            def variable_read(target)
              span = target.span
              case target
              in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:]
                Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
              in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode[name:]
                Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode.new(span:, name:)
              in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode[name:]
                Compiler::ASTIR::BareRubyAST::ClassVariableReadNode.new(span:, name:)
              in Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode[name:]
                Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode.new(span:, name:)
              in Compiler::ASTIR::BareRubyAST::ConstantTargetNode[name:, qualified:, receiver:]
                read = Compiler::ASTIR::BareRubyAST::ConstantReadNode.new(span:, name:, qualified:)
                receiver_node = receiver.after
                until receiver_node.terminal?
                  read.receiver.insert_before(receiver_node.duplicate)
                  receiver_node = receiver_node.after
                end
                read
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method finds the scope, declares the variable and builds its assignment
            def temporary(node, value)
              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)
                scope = scope.parent
                scope = scope.body.after if scope in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode |
                                                     Compiler::ASTIR::BareRubyAST::BlockNode |
                                                     Compiler::ASTIR::BareRubyAST::LambdaNode
              end
              variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
              scope.variables.insert_before(variable)
              write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span: node.span)
              target = Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span: node.span, variable:)
              write.target.insert_before(target)
              move_chain(value, write.value)
              [write, variable]
            end

            def move_chain(from_terminal, to_terminal)
              node = from_terminal.after
              until node.terminal?
                following = node.after
                to_terminal.insert_before(node.detach)
                node = following
              end
              nil
            end
          end
        end
      end
    end
  end
end

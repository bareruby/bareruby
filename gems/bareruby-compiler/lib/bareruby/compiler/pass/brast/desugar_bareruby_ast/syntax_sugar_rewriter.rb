# frozen_string_literal: true

require_relative "../../../pass"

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
              terminals = node.deconstruct_keys(nil).values.grep(AST::SubCodeBlockTerminalNode)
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
              in AST::UnlessNode[span:, predicate:, statements:, else_clause:]
                if_node = AST::IfNode.new(span:)
                move_chain(predicate, if_node.predicate)
                move_chain(else_clause, if_node.statements)
                move_chain(statements, if_node.subsequent)
                if_node
              else node
              end
            end

            def rescue_modifier(node)
              return node unless node.is_a?(AST::RescueModifierNode)

              node => { span:, expression:, rescue_expression: }
              begin_node = AST::BeginNode.new(span:, else_present: false)
              rescue_node = AST::RescueNode.new(span:, variable: nil)
              move_chain(expression, begin_node.statements)
              move_chain(rescue_expression, rescue_node.statements)
              begin_node.rescue_clauses.insert_before(rescue_node)
              replacements = { node => begin_node }.compare_by_identity
              rewrite_children(rescue_node) { |child| child.tap { it.redirect_references(replacements) } }
              begin_node
            end

            def inheritance(node)
              return node unless node in AST::ClassNode[span:, superclass:, body:]
              return node if superclass.after.terminal?

              call = AST::CallNode.new(span:, name: :include, safe_navigation: false,
                                       forwarding: false, attribute_write: false)
              argument = AST::ArgumentNode.new(span:, name: nil)
              move_chain(superclass, argument.value)
              call.arguments.insert_before(argument)
              body.after.body.insert_after(call)
              node
            end

            # rubocop:disable-next Metrics/MethodLength -- one case builds the call for each kind of target of an assignment
            def attribute_write(node)
              return node unless node in AST::WriteNode[span:, target:, value:]

              case target.after
              in AST::AttributeTargetNode[name:, safe_navigation:, receiver:]
                call = AST::CallNode.new(span:, name: :"#{name}=", safe_navigation:,
                                         forwarding: false, attribute_write: true)
              in AST::IndexTargetNode[receiver:, arguments:]
                call = AST::CallNode.new(span:, name: :[]=, safe_navigation: false,
                                         forwarding: false, attribute_write: true)
                move_chain(arguments, call.arguments)
              else return node
              end
              move_chain(receiver, call.receiver)
              argument = AST::ArgumentNode.new(span:, name: nil)
              move_chain(value, argument.value)
              call.arguments.insert_before(argument)
              call
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method rewrites every kind of target of an operator assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method rewrites every kind of target of an operator assignment
            def operator_write(node)
              return node unless node.is_a?(AST::OperatorWriteNode)

              node => { span:, target:, binary_operator:, value: }

              target_node = target.after
              operation = AST::CallNode.new(
                span:, name: binary_operator, safe_navigation: false, forwarding: false, attribute_write: false
              )
              argument = AST::ArgumentNode.new(span:, name: nil)
              move_chain(value, argument.value)
              operation.arguments.insert_before(argument)
              unless target_node in AST::AttributeTargetNode | AST::IndexTargetNode
                operation.receiver.insert_before(variable_read(target_node))
                write = AST::WriteNode.new(span:)
                write.target.insert_before(target_node.detach)
                write.value.insert_before(operation)
                return write
              end

              statements = AST::StatementsNode.new(span:)
              receiver_write, receiver_variable = temporary(node, target_node.receiver)
              statements.body.insert_before(receiver_write)
              index = target_node.is_a?(AST::IndexTargetNode)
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
              reader = AST::CallNode.new(span:, name: reader_name, safe_navigation: false,
                                         forwarding: false, attribute_write: false)
              writer = AST::CallNode.new(span:, name: :"#{reader_name}=", safe_navigation:,
                                         forwarding: false, attribute_write: true)
              [reader, writer].each do |call|
                receiver_read = AST::LocalVariableReadNode.new(span:, variable: receiver_variable)
                call.receiver.insert_before(receiver_read)
                index_variables.each do |name, variable|
                  index_read = AST::ArgumentNode.new(span:, name:)
                  variable_read = AST::LocalVariableReadNode.new(span:, variable:)
                  index_read.value.insert_before(variable_read)
                  call.arguments.insert_before(index_read)
                end
              end
              operation.receiver.insert_before(reader)
              written = AST::ArgumentNode.new(span:, name: nil)
              written.value.insert_before(operation)
              writer.arguments.insert_before(written)
              statements.body.insert_before(writer)
              statements
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method rewrites every kind of target of a logical assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method rewrites every kind of target of a logical assignment
            def logical_write(node)
              return node unless node in AST::OrWriteNode | AST::AndWriteNode

              node => { span:, target:, value: }
              target_node = target.after
              return node if target_node in AST::ConstantTargetNode | AST::ClassVariableTargetNode

              or_write = node.is_a?(AST::OrWriteNode)
              junction = or_write ? AST::OrNode.new(span:) : AST::AndNode.new(span:)
              unless target_node in AST::AttributeTargetNode | AST::IndexTargetNode
                junction.left.insert_before(variable_read(target_node))
                write = AST::WriteNode.new(span:)
                write.target.insert_before(target_node.detach)
                move_chain(value, write.value)
                junction.right.insert_before(write)
                return junction
              end

              statements = AST::StatementsNode.new(span:)
              receiver_write, receiver_variable = temporary(node, target_node.receiver)
              statements.body.insert_before(receiver_write)
              index = target_node.is_a?(AST::IndexTargetNode)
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
              reader = AST::CallNode.new(span:, name: reader_name, safe_navigation:,
                                         forwarding: false, attribute_write: false)
              writer = AST::CallNode.new(span:, name: :"#{reader_name}=", safe_navigation:,
                                         forwarding: false, attribute_write: true)
              [reader, writer].each do |call|
                receiver_read = AST::LocalVariableReadNode.new(span:, variable: receiver_variable)
                call.receiver.insert_before(receiver_read)
                index_variables.each do |name, variable|
                  index_read = AST::ArgumentNode.new(span:, name:)
                  variable_read = AST::LocalVariableReadNode.new(span:, variable:)
                  index_read.value.insert_before(variable_read)
                  call.arguments.insert_before(index_read)
                end
              end
              written = AST::ArgumentNode.new(span:, name: nil)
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
              in AST::LocalVariableTargetNode[variable:]
                AST::LocalVariableReadNode.new(span:, variable:)
              in AST::InstanceVariableTargetNode[name:]
                AST::InstanceVariableReadNode.new(span:, name:)
              in AST::ClassVariableTargetNode[name:]
                AST::ClassVariableReadNode.new(span:, name:)
              in AST::GlobalVariableTargetNode[name:]
                AST::GlobalVariableReadNode.new(span:, name:)
              in AST::ConstantTargetNode[name:, qualified:, receiver:]
                read = AST::ConstantReadNode.new(span:, name:, qualified:)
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
              until scope.is_a?(AST::ScopeNode)
                scope = scope.parent
                scope = scope.body.after if scope in AST::MethodDefinitionNode | AST::BlockNode | AST::LambdaNode
              end
              variable = AST::VariableDefinitionNode.new(span: nil, name: nil)
              scope.variables.insert_before(variable)
              write = AST::WriteNode.new(span: node.span)
              target = AST::LocalVariableTargetNode.new(span: node.span, variable:)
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

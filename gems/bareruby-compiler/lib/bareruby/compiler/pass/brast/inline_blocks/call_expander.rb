# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # CallExpander stays one class because every step of one expansion reads and writes the same call
          # and the same copy of its callee.
          class CallExpander # rubocop:disable Metrics/ClassLength
            def initialize(call)
              @call = call
              @definition = call.callee.duplicate
              @copies = literal_pairs(call.callee, @definition)
              @scope = enclosing_scope
            end

            def expand
              restore_callees
              write_receivers
              yield_nodes = evaluated_nodes.grep(Compiler::ASTIR::BareRubyAST::YieldNode)
              # The writes take the default values out of the definition, so the environment comes first.
              writes = [new_environment(callee_variables, @definition), *entry_writes]
              move_variables
              statements = new_statements(@call.type)
              replacements = replace_yields(yield_nodes, statements)
              [*writes, *body_statements(@definition)].each { statements.body.insert_before(it) }
              update_references(statements, replacements)
              statements
            end

            private

            def callee_scope = @definition.body.after

            def evaluated_nodes = evaluated_terminals.flat_map { descendants(it) }

            def evaluated_terminals = [*omitted_parameters.map(&:value), callee_scope.body]

            def omitted_parameters
              passed = nodes(@call.arguments).map { duplicated(it.parameter) }
              parameters.reject { passed.include?(it.variable) }
            end

            def enclosing_scope
              scope = @call.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode)
                scope = scope.parent
                scope = scope.body.after if scope in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode |
                                                     Compiler::ASTIR::BareRubyAST::BlockNode |
                                                     Compiler::ASTIR::BareRubyAST::LambdaNode
              end
              scope
            end

            def new_statements(type)
              statements = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span: @call.span)
              statements.type = type
              statements
            end

            def write(variable, values)
              write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span: @call.span)
              write.target.insert_before(
                Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span: @call.span, variable:)
              )
              values.each { write.value.insert_before(it) }
              write
            end

            def entry_writes
              receiver_write = write(callee_scope.variables.after, receiver_values)
              # A parameter counts as left out once its argument leaves the call, so the defaults come first.
              defaults = [*nil_writes(locals), *default_writes]
              writes = [receiver_write, *argument_writes]
              move_failures(writes.last)
              [*writes, *defaults]
            end

            def argument_writes
              detach_chain(@call.arguments).map { write(duplicated(it.parameter), detach_chain(it.value)) }
            end

            # Ruby raises NoMethodError for a nil receiver after it evaluated the arguments.
            def move_failures(last_write) = detach_chain(@call.failures).each { last_write.failures.insert_before(it) }

            def duplicated(variable)
              index = nodes(@call.callee.body.after.variables).index { it.equal?(variable) }
              nodes(callee_scope.variables).fetch(index)
            end

            def default_writes = omitted_parameters.map { write(it.variable, detach_chain(it.value)) }

            def parameters = nodes(@definition.positional_parameters) + nodes(@definition.keyword_parameters)

            # A variable has no type when it takes only the values of calls without a callee.
            def nil_writes(variables)
              nilable = variables.select { it.type == :nil || it.type&.end_with?("?") }
              nilable.map { write(it, [nil_node]) }
            end

            def locals
              passed = parameters - omitted_parameters
              bound = [callee_scope.variables.after, *passed.map(&:variable), *unused_variables]
              nodes(callee_scope.variables).reject { bound.include?(it) }
            end

            def receiver_values
              return [read(enclosing_self)] if @call.receiver.after.terminal?

              detach_chain(@call.receiver)
            end

            def enclosing_self
              scope = @call.parent
              until self_scope?(scope)
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            def self_scope?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (node.variables.after in { name: :self })
            end

            def read(variable)
              read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span: @call.span, variable:)
              read.type = variable.type
              read
            end

            # The other nodes keep their references because the expansion moves the variables of the copy.
            def restore_callees
              variables = nodes(callee_scope.variables).zip(nodes(@call.callee.body.after.variables))
              originals = [[@definition, @call.callee], *variables].to_h.compare_by_identity
              evaluated_nodes.each do |node|
                case node
                when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::ArgumentNode
                  node.redirect_references(originals)
                end
              end
              nil
            end

            def write_receivers
              evaluated_nodes.each do |node|
                next unless node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && node.receiver.after.terminal?

                node.receiver.insert_before(read(callee_scope.variables.after))
              end
              nil
            end

            def replace_yields(yield_nodes, statements)
              yield_nodes.map do |yield_node|
                body = block_body(yield_node, statements)
                yield_node.replace(body)
                [yield_node, body]
              end
            end

            def block_body(yield_node, statements)
              block = copied_block
              body = new_statements(block.return_variable.type)
              retarget_jumps(block, body, statements)
              writes = [new_environment(block_variables(block), block), *block_writes(yield_node, block)]
              [*writes, *body_statements(block)].each { body.body.insert_before(it) }
              move_block_variables(block)
              body
            end

            def block_writes(yield_node, block)
              pairs = argument_parameters(yield_node, block)
              bound = pairs.filter_map(&:last)
              arguments = pairs.flat_map { argument_statements(*it) }
              [*arguments, *nil_writes(block_locals(block, bound)), *parameter_writes(block, bound)]
            end

            def retarget_jumps(block, body, statements)
              all_nodes(block).each do |node|
                case node
                in Compiler::ASTIR::BareRubyAST::NextNode | Compiler::ASTIR::BareRubyAST::EnsureNode[kind: :next]
                  node.target = body if node.target.equal?(block)
                in Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::EnsureNode[kind: :break]
                  node.target = statements if node.target.equal?(block)
                else nil
                end
              end
              nil
            end

            def argument_parameters(yield_node, block)
              arguments = nodes(yield_node.arguments)
              positional = filled_parameters(block, arguments.count { it.name.nil? })
              keywords = nodes(block.keyword_parameters)
              arguments.map do |argument|
                [argument, argument.name ? keywords.find { it.variable.name == argument.name } : positional.shift]
              end
            end

            # Ruby gives values to the parameters without a default value first.
            def filled_parameters(block, count)
              parameters = nodes(block.positional_parameters)
              optional = parameters.reject { it.value.after.terminal? }
              omitted = optional.drop([count - (parameters.size - optional.size), 0].max)
              parameters.reject { |parameter| omitted.any? { it.equal?(parameter) } }
            end

            def argument_statements(argument, parameter)
              values = detach_chain(argument.value)
              parameter ? [write(parameter.variable, values)] : values
            end

            def parameter_writes(block, bound)
              terminals = [block.positional_parameters, block.keyword_parameters, block.block_parameter]
              missing = terminals.flat_map { nodes(it) }.reject { |parameter| bound.any? { it.equal?(parameter) } }
              missing.map { write(it.variable, parameter_values(it)) }
            end

            def block_locals(block, bound)
              terminals = [block.positional_parameters, block.keyword_parameters, block.block_parameter]
              required = terminals.flat_map { nodes(it) }.select { it.value.after.terminal? }
              assigned = [*bound, *required].map(&:variable)
              nodes(block.body.after.variables) - [block.return_variable, *assigned]
            end

            def parameter_values(parameter)
              values = detach_chain(parameter.value)
              values.empty? ? [nil_node] : values
            end

            def body_statements(definition)
              statements = detach_chain(definition.body.after.body)
              statements.empty? ? [nil_node] : statements
            end

            # The scope around the call gets the variables, so without this node nothing would tell that every run of
            # the statements has its own variables. The environments of the calls expanded before keep theirs.
            def new_environment(variables, definition)
              kept = all_nodes(definition).grep(Compiler::ASTIR::BareRubyAST::EnvironmentNode).flat_map(&:variables)
              variables = variables.reject { |variable| kept.any? { it.equal?(variable) } }
              Compiler::ASTIR::BareRubyAST::EnvironmentNode.new(span: @call.span, variables:)
            end

            def block_variables(block)
              nodes(block.body.after.variables).reject { it.equal?(block.return_variable) }
            end

            def move_block_variables(block)
              variables = block_variables(block)
              detach_chain(block.body.after.variables)
              variables.each { @scope.variables.insert_before(it) }
            end

            def copied_block
              copy = @call.block.after.duplicate
              @copies.concat(literal_pairs(@call.block.after.body.after, copy.body.after))
              copy
            end

            def nil_node = Compiler::ASTIR::BareRubyAST::NilNode.new(span: @call.span)

            def callee_variables
              unused = unused_variables
              nodes(callee_scope.variables).reject { |variable| unused.any? { it.equal?(variable) } }
            end

            def move_variables
              variables = callee_variables
              detach_chain(callee_scope.variables)
              variables.each { @scope.variables.insert_before(it) }
            end

            def unused_variables
              parameter = @definition.block_parameter.after
              parameter.terminal? ? [@definition.return_variable] : [@definition.return_variable, parameter.variable]
            end

            def literal_pairs(original, copy)
              pairs = literal?(original) ? [[original, copy]] : []
              terminals(original).zip(terminals(copy)).each do |original_terminal, copy_terminal|
                nodes(original_terminal).zip(nodes(copy_terminal)).each { pairs.concat(literal_pairs(*it)) }
              end
              pairs
            end

            def literal?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) || node.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
            end

            def update_references(statements, replacements)
              removed = [@call.block.after, *all_nodes(@call.block.after)].select { literal?(it) }
              update_callees(removed)
              update_ensures(statements, [[@call, statements], *replacements], removed)
            end

            def update_callees(removed)
              callers.each { |node| node.callees = node.callees.flat_map { callees_for(it, removed) } }
            end

            def update_ensures(statements, replacements, removed)
              ensures = [root, statements].flat_map { all_nodes(it) }.grep(Compiler::ASTIR::BareRubyAST::EnsureNode)
              ensures.each { update_ensure(it, replacements, removed, statements) }
              nil
            end

            def update_ensure(ensure_node, replacements, removed, statements)
              replaced, body = replacements.find { |node, _| node.equal?(ensure_node.source) }
              return ensure_node.delete if foreign?(ensure_node, replaced)

              ensure_node.source = body if replaced
              if ensure_node.target.equal?(@call.block.after)
                ensure_node.target = statements
              elsif removed.include?(ensure_node.target)
                copy_ensure(ensure_node, removed)
              end
            end

            def foreign?(ensure_node, replaced)
              return false unless replaced.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode)

              case ensure_node.kind
              when :break then !ensure_node.target.equal?(@call.block.after)
              when :return
                returns = all_nodes(@call.block.after).grep(Compiler::ASTIR::BareRubyAST::ReturnNode)
                returns.none? { it.target.equal?(ensure_node.target) }
              else false
              end
            end

            def copy_ensure(ensure_node, removed)
              callees_for(ensure_node.target, removed).reverse_each do |literal|
                copy = ensure_node.duplicate
                copy.target = literal
                ensure_node.insert_after(copy)
              end
              ensure_node.delete
            end

            def callers
              all_nodes(root).select do |node|
                (node.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode) ||
                  node.is_a?(Compiler::ASTIR::BareRubyAST::ProcCallNode)) && node.callees
              end
            end

            def callees_for(literal, removed)
              copies = @copies.select { |original, _| original.equal?(literal) }.map(&:last)
              removed.include?(literal) ? copies : [literal, *copies]
            end

            def root
              node = @call
              node = node.parent until node.parent.nil?
              node
            end

            def all_nodes(node) = terminals(node).flat_map { nodes(it) }.flat_map { [it, *all_nodes(it)] }

            def terminals(node)
              node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
            end

            def descendants(terminal)
              found = []
              nodes(terminal).each do |node|
                next if self_scope?(node)

                found << node
                terminals(node).each { found.concat(descendants(it)) }
              end
              found
            end

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def detach_chain(terminal) = nodes(terminal).map(&:detach)
          end
        end
      end
    end
  end
end

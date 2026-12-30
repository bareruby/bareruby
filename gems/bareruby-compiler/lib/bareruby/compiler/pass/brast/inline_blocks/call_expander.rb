# frozen_string_literal: true

require_relative "../../../pass"
require_relative "ensure_copier"
require_relative "running_code"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # CallExpander stays one class because every step of one expansion reads and writes the same call
          # and the same copy of its callee.
          class CallExpander # rubocop:disable Metrics/ClassLength
            # The pairs of a block or a lambda and its copy, in the order of the copying.
            attr_reader :copies

            def initialize(call)
              @call = call
              @definition = call.callee.duplicate
              @copies = literal_pairs(call.callee, @definition)
              @scope = enclosing_scope
            end

            def expand
              restore_callees
              write_receivers
              yield_nodes = evaluated_nodes.grep(AST::YieldNode)
              entry = entry_statements
              move_variables
              statements = new_statements(@call.type)
              replacements = replace_yields(yield_nodes, statements)
              [*entry, *body_statements(@definition)].each { statements.body.insert_before(it) }
              update_references(statements, replacements)
              statements
            end

            private

            def callee_scope = @definition.body.after

            def evaluated_nodes = evaluated_terminals.flat_map { descendants(it) }

            def evaluated_terminals = [*omitted_parameters.map(&:value), callee_scope.body]

            def omitted_parameters
              passed = @call.arguments.map { duplicated(it.parameter) }
              parameters.reject { passed.include?(it.variable) }
            end

            def enclosing_scope
              scope = @call.parent
              until scope.is_a?(AST::ScopeNode)
                scope = scope.parent
                scope = scope.body.after if scope.frame?
              end
              scope
            end

            def new_statements(type)
              statements = AST::StatementsNode.new(span: @call.span)
              statements.type = type
              statements
            end

            def write(variable, values)
              write = AST::WriteNode.new(span: @call.span)
              write.target.insert_before(AST::LocalVariableTargetNode.new(span: @call.span, variable:))
              values.each { write.value.insert_before(it) }
              write
            end

            def entry_statements
              # The writes take the default values out of the definition, so the environment comes first.
              environment = new_environment(callee_variables, @definition)
              receiver_write = write(callee_scope.variables.after, receiver_values)
              # A parameter counts as left out once its argument leaves the call, so the defaults come first.
              defaults = [*nil_writes(locals(environment)), *default_writes]
              writes = [receiver_write, *argument_writes]
              move_failures(writes.last)
              [environment, *writes, *defaults]
            end

            def argument_writes
              detach_chain(@call.arguments).map { write(duplicated(it.parameter), detach_chain(it.value)) }
            end

            # Ruby raises NoMethodError for a nil receiver after it evaluated the arguments.
            def move_failures(last_write) = detach_chain(@call.failures).each { last_write.failures.insert_before(it) }

            def duplicated(variable)
              index = @call.callee.body_scope.variables.find_index { it.equal?(variable) }
              callee_scope.variables.to_a.fetch(index)
            end

            def default_writes = omitted_parameters.map { write(it.variable, detach_chain(it.value)) }

            def parameters = @definition.positional_parameters.to_a + @definition.keyword_parameters.to_a

            # A variable has no type when it takes only the values of calls without a callee.
            def nil_writes(variables)
              nilable = variables.select { it.type == :nil || (it.type && AST::TypeName.nilable?(it.type)) }
              nilable.map { write(it, [nil_node]) }
            end

            # The environment leaves out the variables of the calls expanded before. Those calls write nil to them again
            # each time they run, and the variables that a block captures have no place before their own environment.
            def locals(environment)
              passed = parameters - omitted_parameters
              environment.variables - [callee_scope.variables.after, *passed.map(&:variable)]
            end

            def receiver_values
              return [read(enclosing_self)] if @call.receiver.after.terminal?

              detach_chain(@call.receiver)
            end

            def enclosing_self = @call.enclosing_self_variable

            def self_scope?(node)
              node.is_a?(AST::ScopeNode) && (node.variables.after in { name: :self })
            end

            def read(variable)
              read = AST::LocalVariableReadNode.new(span: @call.span, variable:)
              read.type = variable.type
              read
            end

            # The other nodes keep their references because the expansion moves the variables of the copy.
            def restore_callees
              variables = callee_scope.variables.zip(@call.callee.body_scope.variables.to_a)
              originals = [[@definition, @call.callee], *variables].to_h.compare_by_identity
              evaluated_nodes.each do |node|
                case node
                when AST::CallNode, AST::ArgumentNode
                  node.redirect_references(originals)
                end
              end
              nil
            end

            def write_receivers
              evaluated_nodes.each do |node|
                next unless node.is_a?(AST::CallNode) && node.receiver.after.terminal?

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
              entry = block_entry_statements(yield_node, block)
              [*entry, *body_statements(block)].each { body.body.insert_before(it) }
              move_block_variables(block)
              body
            end

            def block_entry_statements(yield_node, block)
              environment = new_environment(block_variables(block), block)
              pairs = argument_parameters(yield_node, block)
              bound = pairs.filter_map(&:last)
              arguments = pairs.flat_map { argument_statements(*it) }
              locals = block_locals(environment, block, bound)
              [environment, *arguments, *nil_writes(locals), *parameter_writes(block, bound)]
            end

            def retarget_jumps(block, body, statements)
              all_nodes(block).each do |node|
                case node
                in AST::NextNode | AST::EnsureNode[kind: :next]
                  node.target = body if node.target.equal?(block)
                in AST::BreakNode | AST::EnsureNode[kind: :break]
                  node.target = statements if node.target.equal?(block)
                else nil
                end
              end
              nil
            end

            def argument_parameters(yield_node, block)
              arguments = yield_node.arguments.to_a
              positional = filled_parameters(block, arguments.count { it.name.nil? })
              keywords = block.keyword_parameters.to_a
              arguments.map do |argument|
                [argument, argument.name ? keywords.find { it.variable.name == argument.name } : positional.shift]
              end
            end

            # Ruby gives values to the parameters without a default value first.
            def filled_parameters(block, count)
              parameters = block.positional_parameters.to_a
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
              missing = terminals.flat_map(&:to_a).reject { |parameter| bound.any? { it.equal?(parameter) } }
              missing.map { write(it.variable, parameter_values(it)) }
            end

            def block_locals(environment, block, bound)
              terminals = [block.positional_parameters, block.keyword_parameters, block.block_parameter]
              required = terminals.flat_map(&:to_a).select { it.value.after.terminal? }
              environment.variables - [*bound, *required].map(&:variable)
            end

            def parameter_values(parameter)
              values = detach_chain(parameter.value)
              values.empty? ? [nil_node] : values
            end

            def body_statements(definition)
              statements = detach_chain(definition.body_scope.body)
              statements.empty? ? [nil_node] : statements
            end

            # The scope around the call gets the variables, so without this node nothing would tell that every run of
            # the statements has its own variables. The environments of the calls expanded before keep theirs.
            def new_environment(variables, definition)
              kept = all_nodes(definition).grep(AST::EnvironmentNode).flat_map(&:variables)
              variables = variables.reject { |variable| kept.any? { it.equal?(variable) } }
              AST::EnvironmentNode.new(span: @call.span, variables:)
            end

            def block_variables(block)
              block.body_scope.variables.reject { it.equal?(block.return_variable) }
            end

            def move_block_variables(block)
              variables = block_variables(block)
              detach_chain(block.body_scope.variables)
              variables.each { @scope.variables.insert_before(it) }
            end

            def copied_block
              copy = @call.block.after.duplicate
              @copies.concat(literal_pairs(@call.block.after, copy))
              copy
            end

            def nil_node = AST::NilNode.new(span: @call.span)

            def callee_variables
              unused = unused_variables
              callee_scope.variables.reject { |variable| unused.any? { it.equal?(variable) } }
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
              pairs = original.block_literal? ? [[original, copy]] : []
              original.sub_code_blocks.each do |name, terminal|
                terminal.zip(copy.sub_code_blocks[name].to_a).each { pairs.concat(literal_pairs(*it)) }
              end
              pairs
            end

            # The nodes in the statements have references to update too, so they stay in the tree until the end.
            def update_references(statements, replacements)
              @call.insert_before(statements)
              update_ensures(statements, [[@call, statements], *replacements])
              removed = removed_literals
              EnsureCopier.new(@call, removed, @copies).copy
              update_callees(removed)
              statements.detach
            end

            # Some copies are not in the tree: the copy of the block, whose statements replace a yield, the literals in
            # the default value of a parameter that takes an argument, and those in the clauses that update_ensures
            # deleted.
            def removed_literals
              tree = root
              literals = [@call.block.after, *all_nodes(@call.block.after)].select(&:block_literal?)
              literals.concat(@copies.map(&:last).reject { it.inside?(tree) })
            end

            # A yield in a copied literal can run any copy of that literal, but duplicate made its callees name only the
            # copy around it, so the callees get their originals back first.
            def update_callees(removed)
              originals = original_literals
              copies = @copies.group_by(&:first)
              callers.each do |node|
                node.callees = node.callees.flat_map { callees_for(originals.fetch(it, it), copies, removed) }
              end
            end

            # An ensure clause can copy a literal that is already a copy.
            def original_literals
              @copies.each_with_object({}.compare_by_identity) do |(original, copy), originals|
                originals[copy] = originals.fetch(original, original)
              end
            end

            # The callees name only some copies of a literal until update_callees, so this has all copies of each one.
            def same_literals
              copies = original_literals.group_by(&:last).map { |original, pairs| [original, *pairs.map(&:first)] }
              copies.each_with_object({}.compare_by_identity) { |same, table| same.each { table[it] = same } }
            end

            def update_ensures(statements, replacements)
              ensures = all_nodes(root).grep(AST::EnsureNode)
              ensures.each { update_ensure(it, replacements, statements) }
              bodies = replacements.drop(1).map(&:last)
              delete_foreign(ensures.select { it.inside?(statements) && passes_yield?(it, bodies) })
              nil
            end

            def update_ensure(ensure_node, replacements, statements)
              replaced, body = replacements.find { |node, _| node.equal?(ensure_node.source) }
              ensure_node.source = body if replaced
              ensure_node.target = statements if ensure_node.target.equal?(@call.block.after)
            end

            def passes_yield?(ensure_node, bodies)
              %i[break return].include?(ensure_node.kind) && bodies.any? { it.inside?(ensure_node.source) }
            end

            # The callee has a way for every block that its calls pass, but only this block runs here. A jump leaves the
            # source only if the call or the method that it ends has begun the source.
            def delete_foreign(ways)
              copies = same_literals
              codes = Hash.new { |hash, code| hash[code] = RunningCode.new(code, copies) }.compare_by_identity
              ways.reject { passed?(it, codes) }.each(&:delete)
            end

            def passed?(ensure_node, codes)
              target = ensure_node.target
              return false unless codes[ensure_node.source].jump_to?(target)

              ended = target.is_a?(AST::BlockNode) ? target.parent : target
              ended.nil? || codes[ended].include?(ensure_node.source)
            end

            def callers
              all_nodes(root).select { it.block_call? && it.callees }
            end

            def callees_for(literal, copies, removed)
              callees = copies.fetch(literal, []).flat_map { |_, copy| callees_for(copy, copies, removed) }
              removed.include?(literal) ? callees : [literal, *callees]
            end

            def root
              node = @call
              node = node.parent until node.parent.nil?
              node
            end

            def all_nodes(node) = node.each_descendant.to_a

            def descendants(terminal)
              found = []
              terminal.each do |node|
                next if self_scope?(node)

                found << node
                node.sub_code_blocks.each_value { found.concat(descendants(it)) }
              end
              found
            end

            def detach_chain(terminal) = terminal.to_a.map(&:detach)
          end
        end
      end
    end
  end
end

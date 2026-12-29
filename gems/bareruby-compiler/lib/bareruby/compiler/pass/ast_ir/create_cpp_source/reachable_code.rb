# frozen_string_literal: true

require_relative "block_binding"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # ReachableCode follows the program in the order it runs, so that the statements it never reaches are
          # neither written nor checked. A node it reaches that always fails stops the compilation.
          class ReachableCode # rubocop:disable Metrics/ClassLength -- one class follows every kind of node
            DECLARATIONS = [
              Compiler::ASTIR::BareRubyAST::VariableDefinitionNode, Compiler::ASTIR::BareRubyAST::ExceptionRegionNode,
              Compiler::ASTIR::BareRubyAST::EnvironmentNode, Compiler::ASTIR::BareRubyAST::FailureNode
            ].freeze
            LITERALS = [
              Compiler::ASTIR::BareRubyAST::IntegerNode, Compiler::ASTIR::BareRubyAST::FloatNode,
              Compiler::ASTIR::BareRubyAST::SymbolNode, Compiler::ASTIR::BareRubyAST::TrueNode,
              Compiler::ASTIR::BareRubyAST::FalseNode, Compiler::ASTIR::BareRubyAST::NilNode
            ].freeze

            CLASS_DEFINITIONS = [
              Compiler::ASTIR::BareRubyAST::ClassNode, Compiler::ASTIR::BareRubyAST::ModuleNode,
              Compiler::ASTIR::BareRubyAST::SingletonClassNode
            ].freeze

            def initialize(root)
              @root = root
              @methods = {}.compare_by_identity
              @visited = {}.compare_by_identity
              @incomplete = {}.compare_by_identity
              @targets = {}.compare_by_identity
              @invocations = {}.compare_by_identity
              @skipped = {}.compare_by_identity
              @undetermined = nil
            end

            def trace
              chain(@root.programs).all? { reach(it) }
              reach_failures
              # A failure in the method that a call reaches also leaves the type undecided, so that failure comes first.
              stop(@undetermined, "cannot determine the return type of '#{@undetermined.name}'") if @undetermined

              self
            end

            def visited?(node) = @visited.key?(node)

            def method?(method_definition) = @methods.key?(method_definition)

            def completes?(node) = !@incomplete.key?(node)

            def accepts?(definition, names) = mismatch(definition, names).nil?

            def skipped?(terminal) = terminal.reachable == false || @skipped.key?(terminal)

            private

            # These methods follow the program and may stop the compilation, so a name that ends with ? would
            # hide what they do. Each one returns whether the program goes on after the nodes it followed.
            # rubocop:disable Naming/PredicateMethod

            # A declaration in a chain is not one of the statements or elements of the chain.
            def chain(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node unless declaration?(node)
                node = node.after
              end
              nodes
            end

            def reach_failures
              raises = chain(@root.failures).map { it.body.after.body.before }
              raises.select { it.callee && it.failure_class.nil? }.each { reach_method(it.callee, []) }
            end

            def declaration?(node)
              DECLARATIONS.any? { node.is_a?(it) }
            end

            def reach(node)
              return completes?(node) if @visited.key?(node)

              @visited[node] = true
              @incomplete[node] = true unless evaluate(node)
              completes?(node)
            end

            def reach_chain(terminal) = chain(terminal).all? { reach(it) }

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case follows every kind of node
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case follows every kind of node
            def evaluate(node)
              case node
              in Compiler::ASTIR::BareRubyAST::ProgramNode[scope:] then reach_chain(scope) || @targets.key?(node)
              in Compiler::ASTIR::BareRubyAST::StatementsNode[body:] then reach_chain(body) || @targets.key?(node)
              in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode
                reach_chain(node.body)
              in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then true
              in Compiler::ASTIR::BareRubyAST::IfNode then reach_if(node)
              in Compiler::ASTIR::BareRubyAST::CaseNode then reach_case(node)
              in Compiler::ASTIR::BareRubyAST::AndNode | Compiler::ASTIR::BareRubyAST::OrNode then reach_logical(node)
              in Compiler::ASTIR::BareRubyAST::AndWriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode
                reach_logical_write(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then reach_write(node)
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode then reach_constant(node)
              in Compiler::ASTIR::BareRubyAST::ClassVariableReadNode[owners: []] then fail_class_variable(node)
              in Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode
                reach_loop(node)
              in Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode |
                 Compiler::ASTIR::BareRubyAST::ReturnNode
                reach_jump(node)
              in Compiler::ASTIR::BareRubyAST::RetryNode then false
              in Compiler::ASTIR::BareRubyAST::BeginNode then reach_begin(node)
              in Compiler::ASTIR::BareRubyAST::CallNode then reach_call(node)
              in Compiler::ASTIR::BareRubyAST::SuperNode then reach_super(node)
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode then reach_new_instance(node)
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode then reach_raise(node)
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then reach_primitive_call(node)
              in Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode then reach_embedded_statements(node)
              in Compiler::ASTIR::BareRubyAST::YieldNode | Compiler::ASTIR::BareRubyAST::ProcCallNode
                reach_invocation(node)
              in Compiler::ASTIR::BareRubyAST::BlockNode | Compiler::ASTIR::BareRubyAST::LambdaNode
                reach_literal(node)
              else node.sub_code_blocks.each_value.all? { reach_chain(it) }
              end
            end

            def reach_if(node)
              return false unless reach_chain(node.predicate)

              skip_side(node.predicate, node.statements, true)
              skip_side(node.predicate, node.subsequent, false)
              sides = [node.statements, node.subsequent].reject { skipped?(it) }
              sides.map { reach_chain(it) }.any?
            end

            def reach_case(node)
              reach_chain(node.predicate) && entered_sides(node).map { reach_chain(it) }.any?
            end

            # A condition that does not complete keeps Ruby from trying the conditions after it.
            def entered_sides(node)
              whens = chain(node.conditions)
              tried = whens.take_while { reach_chain(it.conditions) }
              return [*whens.map(&:statements), node.else_clause] if tried.size == whens.size

              stopped = whens.fetch(tried.size)
              [*tried, *(stopped if completes?(stopped.conditions.after))].map(&:statements)
            end

            def reach_logical(node)
              return false unless reach_chain(node.left)

              skip_side(node.left, node.right, node.is_a?(Compiler::ASTIR::BareRubyAST::AndNode))
              reach_optional(node.right, node)
            end

            # One copy of a method always or never has a block, so a side that block_given? decides never runs in it.
            def skip_side(condition, side, needed)
              @skipped[side] = true if block_given(condition.before) == !needed
            end

            def block_given(node)
              return unless node in { callee: { kind: :builtin_def, name: :block_given? } }

              type = block_type(node)
              return false if [nil, :nil].include?(type)

              true unless type.end_with?("?")
            end

            def block_type(node)
              node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              chain(node.block_parameter).first&.variable&.type if node
            end

            def reach_optional(terminal, node)
              skipped?(terminal) || reach_chain(terminal) || node.type != :never
            end

            def reach_write(node)
              return false unless reach_chain(node.target) && reach_chain(node.value)

              check_target(node)
              true
            end

            # Ruby reads the target before it evaluates the value.
            def reach_logical_write(node)
              return false unless reach_chain(node.target)

              target = node.target.after
              and_write = node.is_a?(Compiler::ASTIR::BareRubyAST::AndWriteNode)
              fail_class_variable(target) if and_write && no_owner?(target)
              check_target(node)
              reach_optional(node.value, node)
            end

            def check_target(node)
              target = node.target.after
              stop(node, "class variable access from toplevel") if no_owner?(target)
              return unless target.is_a?(Compiler::ASTIR::BareRubyAST::ConstantTargetNode) && target.type.nil?

              fail_constant(target) unless [target.receiver, node.value].any? { undetermined?(it.before) }
            end

            def no_owner?(target) = (target in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode[owners: []])

            def reach_constant(node)
              return false unless reach_chain(node.receiver)

              fail_constant(node) if node.owners == [] && !undetermined?(node.receiver.before)
              true
            end

            def fail_constant(node) = stop(node, "cannot resolve constant #{node.name}")

            def fail_class_variable(node) = stop(node, "uninitialized class variable #{node.name}")

            def reach_loop(node)
              entered = reach_chain(node.predicate)
              skip_side(node.predicate, node.statements, node.is_a?(Compiler::ASTIR::BareRubyAST::WhileNode))
              reach_chain(node.statements) if entered && !skipped?(node.statements)
              entered || @targets.key?(node)
            end

            # A next to a loop tests the condition of the loop again, so it does not end the loop.
            def reach_jump(node)
              return false unless reach_chain(node.value)

              stop(node, "break from proc-closure") if proc_break?(node)
              stop(node, "unexpected return") if class_return?(node)
              target = node.target || program(node)
              @targets[target] = true unless node.is_a?(Compiler::ASTIR::BareRubyAST::NextNode) && loop?(target)
              false
            end

            # A class body is not a method, so a return in a block there has nothing to end.
            def class_return?(node)
              return false unless node.is_a?(Compiler::ASTIR::BareRubyAST::ReturnNode) && node.target.nil?

              node = node.parent until node.nil? || CLASS_DEFINITIONS.any? { node.is_a?(it) }
              !node.nil?
            end

            # The call that made the Proc has returned by the time its block runs, so the break has nothing to end.
            def proc_break?(node)
              target = node.target
              node.is_a?(Compiler::ASTIR::BareRubyAST::BreakNode) &&
                target.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) &&
                (target.parent in { callee: { kind: :builtin_def, name: :proc } })
            end

            def program(node)
              node = node.parent until node.is_a?(Compiler::ASTIR::BareRubyAST::ProgramNode)
              node
            end

            def loop?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::WhileNode) || node.is_a?(Compiler::ASTIR::BareRubyAST::UntilNode)
            end

            def reach_begin(node)
              completed = reach_chain(node.statements)
              completed &&= reach_chain(node.else_clause) if node.else_clause
              ended = reach_ensures(node, node.ensure_clause, completed)
              [ended, *chain(node.rescue_clauses).map { reach_rescue(it) }].any?
            end

            # Ruby reads the classes of a clause only for an exception that no clause before it caught.
            def check_exceptions(clause)
              return if skipped?(clause.exceptions)

              reach_chain(clause.exceptions)
              return if chain(clause.exceptions).all? { undetermined?(it) || class_value?(it) }

              stop(clause, "class or module required for rescue clause")
            end

            def class_value?(node) = (node in { type: Symbol => type }) && type.start_with?("#<Class:")

            def reach_rescue(clause)
              check_exceptions(clause)
              return false if skipped?(clause.statements)

              @visited[clause] = true
              completed = reach_ensures(clause, clause.ensure_clauses, reach_chain(clause.statements))
              @incomplete[clause] = true unless completed
              completed
            end

            # InferTypes makes one copy of an ensure for every way that leaves the body and leaves the original,
            # whose kind is nil, when no way does. The source of the copy for an exception is only one of the nodes
            # that raise it.
            def reach_ensures(owner, terminal, completed)
              ways = chain(terminal).select(&:kind)
              ways.select! do |way|
                next completed if way.source.equal?(owner)

                way.kind == :exception || @visited.key?(way.source)
              end
              ways.each { reach(it) }
              completed && ways.all? { !it.source.equal?(owner) || completes?(it) }
            end

            def reach_call(node)
              return false unless reach_chain(node.receiver)
              return true if skipped?(node.arguments)
              return skippable?(node) unless reach_chain(node.arguments) && reach_chain(node.block)

              reach_callees(node, [node.callee, node.nil_callee].compact)
              node.type != :never
            end

            def reach_callees(node, callees)
              @undetermined ||= node if node.type.nil?
              unless skippable?(node)
                fail_call(node) if callees.empty? && determined?(node, node.receiver)
                check_arguments(node, callees)
              end
              check_literal(node)
              reach_methods(callees, node)
            end

            def check_literal(node)
              return unless node.callee in { kind: :builtin_def, name: :proc | :lambda => name }

              block = node.block.after
              stop(node, "tried to create Proc object without a block") if block.terminal? || nil_block?(block)
              literal = block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
              stop(node, "the lambda method requires a literal block") if name == :lambda && !literal
            end

            def nil_block?(block)
              return false unless block.is_a?(Compiler::ASTIR::BareRubyAST::BlockArgumentNode)

              block.expression.before in Compiler::ASTIR::BareRubyAST::NilNode | { type: :nil }
            end

            def reach_callee(node, missing)
              callees = [node.callee].compact
              stop(node, missing) if callees.empty? && determined?(node)
              check_arguments(node, callees)
              reach_methods(callees, node)
            end

            # The call fails only when none of the methods it can reach takes its arguments.
            def check_arguments(node, callees)
              names = names(node)
              stop(node, mismatch(callees.first, names)) if callees.any? && callees.none? { accepts?(it, names) }
            end

            # InferTypes finds no method either when it could not decide the type of an operand, and then what
            # kept the type undecided is the failure to report.
            def determined?(node, *receiver)
              [*receiver, *chain(node.arguments).map(&:value)].none? { undetermined?(it.before) }
            end

            def undetermined?(value)
              case value
              in Compiler::ASTIR::BareRubyAST::WriteNode then undetermined?(value.value.before)
              in Compiler::ASTIR::BareRubyAST::YieldNode | Compiler::ASTIR::BareRubyAST::ProcCallNode
                value.callees.to_a.any? { it.return_variable.type.nil? }
              in Compiler::ASTIR::BareRubyAST::SuperNode then value.callee&.return_variable&.type.nil?
              else value in { type: nil }
              end
            end

            # The tree does not tell a name that nothing defines from native definitions that do not take the types
            # of the arguments, so the message fits both.
            def fail_call(node) = stop(node, "no definition of '#{node.name}' accepts this call")

            def stop(node, message)
              raise Compiler::Error, "#{node.span.path}:#{node.span.start_line}: #{message}"
            end

            # The type of a safe navigation call includes nil where its receiver may be nil and skips the call.
            def skippable?(node) = node.safe_navigation && (node.type == :nil || node.type&.end_with?("?"))

            def reach_super(node)
              return false unless reach_chain(node.arguments) && reach_chain(node.block)

              reach_callee(node, "no superclass method for super accepts this call")
              !never?([node.callee].compact) || chain(node.block).any?
            end

            def reach_new_instance(node)
              return false unless reach_chain(node.arguments) && reach_chain(node.block)

              reach_callee(node, "no definition of 'initialize' accepts this call")
              !never?([node.callee].compact)
            end

            def reach_primitive_call(node)
              return false unless reach_chain(node.arguments)

              index = node.arguments.after.value.before if %i[array_element array_store].include?(node.name)
              nil_index = (index in Compiler::ASTIR::BareRubyAST::NilNode | { type: :nil })
              stop(node, "no implicit conversion from nil to integer") if nil_index
              true
            end

            def reach_raise(node)
              return false unless reach_chain(node.arguments)

              message = "exception class/object expected"
              message = "no definition of 'initialize' accepts this call" if node.exception_class
              stop(node, message) if %i[NoMethodError TypeError].include?(node.failure_class)
              names = message_names(node)
              stop(node, mismatch(node.callee, names)) if node.failure_class == :ArgumentError
              reach_method(node.callee, names) if node.callee
              false
            end

            # The class a raise creates takes the message alone, and InferTypes links the message to its parameter only
            # when initialize accepts it.
            def message_names(node)
              arguments = chain(node.arguments)
              rejected = node.failure_class && accepts?(node.callee, [])
              arguments.size == 2 || arguments.any?(&:parameter) || rejected ? [nil] : []
            end

            def reach_embedded_statements(node)
              return false unless reach_chain(node.body)

              methods = text_methods(node)
              fail_text(node) if methods.empty?
              methods.compact.each { reach_method(it, []) }
              methods.any? { !never?([it].compact) }
            end

            # The method that makes the text of the value and the one that makes the text of nil, without the ones that
            # fail. A string is its own text, so it has nil in the place of a method.
            def text_methods(node)
              ways = [[node.callee, node.failure_class]]
              ways << [node.nil_callee, node.nil_failure_class] if node.type&.end_with?("?")
              ways.reject(&:last).map(&:first)
            end

            def fail_text(node)
              callee = node.callee || node.nil_callee
              stop(node, callee ? mismatch(callee, []) : "no definition of 'to_s' accepts this call")
            end

            def reach_invocation(node)
              return false unless reach_passed_values(node)

              names = names(node)
              callees = node.callees.to_a
              yielding = node.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode)
              stop(node, "no block given (yield)") if yielding && callees.empty?
              check_arguments(node, callees)
              accepting = callees.select { accepts?(it, names) }
              accepting.each { invoke(it, (names unless destructures?(node, it))) }
              !never?(accepting)
            end

            # A yield has no way to pass a block.
            def reach_passed_values(node)
              [node.arguments, node.sub_code_blocks[:block]].compact.all? { reach_chain(it) }
            end

            def destructures?(node, literal) = !BlockBinding.new(node, literal).array_type.nil?

            # A block runs only when both the call that passes it and a yield to it are reached, in either order.
            def reach_literal(literal)
              @invocations.fetch(literal, []).each { reach_body(literal, it) }
              true
            end

            # rubocop:enable Naming/PredicateMethod

            def never?(callees) = callees.any? && callees.all? { it.return_variable.type == :never }

            def names(node) = chain(node.arguments).map(&:name)

            def reach_methods(callees, node)
              names = names(node)
              callees.select { accepts?(it, names) }.each { reach_method(it, names) }
              return unless callees.any? { it.kind == :native_def }

              chain(node.block).grep(Compiler::ASTIR::BareRubyAST::BlockNode).each { reach_chain(it.body) }
            end

            def reach_method(method_definition, names)
              return if @methods.key?(method_definition)

              @methods[method_definition] = true
              reach_body(method_definition, names)
            end

            def invoke(literal, names)
              (@invocations[literal] ||= []) << names
              reach_body(literal, names) if @visited.key?(literal)
            end

            def reach_body(definition, names)
              return reach_destructured(definition) unless names

              omitted_parameters(definition, names).all? { reach_chain(it.value) } && reach_chain(definition.body)
            end

            # The number of elements decides at run time whether a default value of a positional parameter runs.
            def reach_destructured(literal)
              chain(literal.positional_parameters).each { reach_chain(it.value) }
              omitted_keywords(literal, []).all? { reach_chain(it.value) } && reach_chain(literal.body)
            end

            def omitted_parameters(definition, names)
              positional = chain(definition.positional_parameters)
              omitted = [positional.size - names.count(nil), 0].max
              keywords = omitted_keywords(definition, names)
              # Ruby sets the keywords whose default values are literals before it evaluates any default value.
              literals = keywords.select { chain(it.value) in [node] and LITERALS.include?(node.class) }
              [*literals, *positional.select { default?(it) }.last(omitted), *(keywords - literals)]
            end

            def omitted_keywords(definition, names)
              chain(definition.keyword_parameters).select { default?(it) && !names.include?(it.variable.name) }
            end

            def default?(parameter) = !parameter.value.after.terminal?

            def mismatch(definition, names)
              range = positional_range(definition)
              given = names.count(nil)
              return count_mismatch(given, range) unless BlockBinding.loose?(definition) || range.cover?(given)
              return if definition in { forwarding: true }

              keyword_mismatch("missing", missing_keywords(definition, names)) ||
                keyword_mismatch("unknown", unknown_keywords(definition, names))
            end

            def count_mismatch(given, range)
              expected = range.end ? range.minmax.uniq.join("..") : "#{range.begin}+"
              "wrong number of arguments (given #{given}, expected #{expected})"
            end

            def keyword_mismatch(problem, names)
              "#{problem} keyword#{"s" if names.size > 1}: #{names.map(&:inspect).join(", ")}" if names.any?
            end

            # The parameters that a forwarding method takes for one call have no span, and another call may pass others.
            def positional_range(definition)
              forwarding = (definition in { forwarding: true })
              parameters = chain(definition.positional_parameters)
              parameters = parameters.select(&:span) if forwarding
              required = parameters.count { !default?(it) }
              required..(parameters.size unless forwarding)
            end

            def missing_keywords(definition, names)
              chain(definition.keyword_parameters).reject { default?(it) }.map { it.variable.name } - names
            end

            def unknown_keywords(definition, names)
              names.compact - chain(definition.keyword_parameters).map { it.variable.name }
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "ending_clauses"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # LeavingCode tells which jumps out of a block may go through each call. The target of a jump is the node that
          # it goes to: the block whose call a break ends, or the method, the lambda or the program that a return ends.
          #
          # A method is written once for all blocks of one type, so the variable for the block of the method stands for
          # the jumps of the block until a call tells which block it passes. Without that, a return in one block would
          # add checks to the calls that pass other blocks.
          class LeavingCode # rubocop:disable Metrics/ClassLength -- one class follows the jumps through the calls
            FRAMES_AND_PROGRAMS = [AST::MethodDefinitionNode, AST::BlockNode, AST::LambdaNode, AST::ProgramNode].freeze
            # These nodes give a value to their variable without an assignment.
            GIVING_NODES = [AST::ParameterNode, AST::RescueNode, AST::ForNode].freeze

            attr_reader :jumps

            def initialize(root)
              collect_nodes(root)
              @jumps = @nodes.select { leaves?(it) }
              @leaving = Hash.new { |table, frame| table[frame] = {}.compare_by_identity }.compare_by_identity
              @passing = {}.compare_by_identity
              @ending_clauses = EndingClauses.new(self)
              return unless any?

              collect_targets
              collect_calls
              trace_jumps
            end

            def any? = @jumps.any?

            def leaves?(jump)
              case jump
              when AST::ReturnNode, AST::BreakNode
                !jump.running_variable.nil?
              else false
              end
            end

            def number(target) = @numbers.fetch(target)

            def all_targets = @numbers.keys

            # Tells whether a jump may leave the function.
            def left?(function) = @leaving[function].any?

            def target(jump) = jump.target || enclosing(jump, [AST::ProgramNode])

            # The targets of the jumps that the call may end with.
            def targets(call) = jumps_out(call).map { target(it) }.uniq(&:object_id)

            # The jumps that the call may end with.
            def jumps_out(call)
              return [] unless any?

              @passing[call] ||= resolve(items(call)).select { passes?(call, target(it)) }
            end

            def kind(target) = breaks?(target) ? :break : :return

            # The calls in the node that the jump to the target may end.
            def calls(node, target)
              return [] unless any?

              @calls.select { it.inside?(node) && targets(it).include?(target) }
            end

            # The calls that the jump may end when it leaves the function.
            def calls_ended_by(jump, function)
              @callers.fetch(function, []).select { jumps_out(it).include?(jump) }
            end

            # A break ends the call that takes the block, and a return ends the method, the lambda or the program.
            def arrives?(call, target)
              breaks?(target) ? target.parent.equal?(call) : frame(call).equal?(target)
            end

            # Another run of the function of the target may be between the jump and its target.
            def repeated?(target) = @reached.fetch(target).key?(home(target))

            def breaks?(target)
              target.is_a?(AST::BlockNode) && !(target.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end

            def variable(target) = @variables.fetch(target)

            # Tells whether an ensure clause ends a jump that goes from the node to the target.
            def ended?(node, target) = @ending_clauses.ended?(node, target)

            def frame(node) = enclosing(node, FRAMES_AND_PROGRAMS)

            def frame?(node) = FRAMES_AND_PROGRAMS.any? { node.is_a?(it) }

            # A block that may run after its target has ended reads the variable to know that.
            def ending?(variable) = @ending.any? { it.equal?(variable) }

            private

            def collect_nodes(root)
              nodes = descendants(root)
              @nodes = nodes.reject { it.completes.nil? }
              @writes = @nodes.grep(AST::LocalVariableTargetNode).group_by(&:variable).compare_by_identity
              variables = nodes.select { |node| GIVING_NODES.any? { node.is_a?(it) } }.map(&:variable)
              @given = variables.to_h { [it, true] }.compare_by_identity
            end

            def collect_targets
              @variables = @jumps.to_h { [target(it), it.running_variable] }.compare_by_identity
              @numbers = @variables.keys.each.with_index(1).to_h.compare_by_identity
              @ending = @jumps.reject { it.failures.after.terminal? }.map(&:running_variable).uniq(&:object_id)
            end

            def collect_calls
              @calls = @nodes.select { callees(it).any? }
              @called = @calls.group_by { frame(it) }.compare_by_identity
              @callers = callers
              @passing_calls = passing_calls
              @reached = @numbers.keys.to_h { [it, frames_from(home(it))] }.compare_by_identity
            end

            # The check of the targets has to know where the jumps go, so it runs before the clauses end some of them.
            # It also runs before the assignments tell the blocks of a variable. No call takes a jump of a Proc that the
            # method never passes, so a check after that would reject a program that CRuby runs.
            def trace_jumps
              follow_jumps { false }
              check_targets
              @assignments_known = @nodes.grep(AST::BlockArgumentNode).any?
              ending = @nodes.grep(AST::EnsureNode).any? { it.completes == false }
              leave_out_jumps if @assignments_known || ending
            end

            # The block tells whether an item ends in the function of the node.
            def follow_jumps(&)
              @jumps.each { @leaving[frame(it)][it] = true unless yield(it, it) }
              until (found = @calls.flat_map { passed_on(it, &) }).empty?
                found.each { |frame, item| @leaving[frame][item] = true }
              end
            end

            def leave_out_jumps
              [@leaving, @passing].each(&:clear)
              follow_jumps { |node, item| resolve([item]).all? { ended?(node, target(it)) } }
              @passing.clear
            end

            # The jumps that the call lets out of the function around it and that the walk has not found before.
            def passed_on(call)
              frame = frame(call)
              found = items(call).select { goes_on?(call, it) && !@leaving[frame].key?(it) && !yield(call, it) }
              found.map { [frame, it] }
            end

            # A jump always fails when no call that it can come out of is in the function of its target.
            def check_targets
              @jumps.each do |jump|
                target = target(jump)
                next if @calls.any? { arrives?(it, target) && targets(it).include?(target) }

                message = breaks?(target) ? "break from proc-closure" : "unexpected return"
                raise Compiler::Error, "#{jump.span.path}:#{jump.span.start_line}: #{message}"
              end
            end

            # The calls that pass a block to a method, under the variable for the block of the method.
            def passing_calls
              table = Hash.new { |calls, variable| calls[variable] = [] }.compare_by_identity
              @calls.each { |call| callees(call).each { table[block_variable(it)] << call if block_variable(it) } }
              table
            end

            def callers
              table = Hash.new { |calls, function| calls[function] = [] }.compare_by_identity
              @calls.each { |call| callees(call).uniq(&:object_id).each { table[it] << call } }
              table
            end

            def frames_from(frame)
              reached = {}.compare_by_identity
              waiting = [frame]
              while (current = waiting.pop)
                called = @called.fetch(current, []).flat_map { callees(it) }.reject { reached.key?(it) }
                called.each { reached[it] = true }
                waiting.concat(called)
              end
              reached
            end

            def goes_on?(call, item)
              return true if item.is_a?(AST::VariableDefinitionNode)

              target = target(item)
              passes?(call, target) && (repeated?(target) || !home(target).equal?(frame(call)))
            end

            def passes?(call, target)
              return arrives?(call, target) || repeated?(target) if home(target).equal?(frame(call))

              @reached.fetch(target).key?(frame(call))
            end

            def home(target) = breaks?(target) ? frame(target.parent) : target

            def items(call)
              return [call.block_parameter] if call.is_a?(AST::YieldNode)

              callees(call).flat_map do |callee|
                own = block_variable(callee)
                @leaving[callee].keys.flat_map { it.equal?(own) ? passed_items(call) : [it] }
              end.uniq(&:object_id)
            end

            def passed_items(call, followed = {}.compare_by_identity)
              block = call.sub_code_blocks[:block]&.after
              case block
              when AST::BlockNode then @leaving[block].keys
              when AST::BlockArgumentNode then handed_items(block.expression.before, followed)
              else call.is_a?(AST::SuperNode) ? [method_block(call)].compact : []
              end
            end

            # The value of any other expression can be any block.
            def handed_items(value, followed)
              return variable_items(value, followed) if value.is_a?(AST::LocalVariableReadNode)
              return @jumps unless @assignments_known

              case value
              when AST::NilNode then []
              when AST::LambdaNode then @leaving[value].keys
              else makes_proc?(value) ? passed_items(value, followed) : @jumps
              end
            end

            def makes_proc?(value)
              value in AST::CallNode[callee: { kind: :builtin_def, name: :proc | :lambda }]
            end

            # A variable holds the block of the method, or the values that the program assigns to it.
            def variable_items(read, followed)
              variable = read.variable
              return [] if followed.key?(variable)

              block = [method_block(read)].select { variable.equal?(it) }
              return block if block.any? && !@writes.key?(variable)
              return @jumps unless assigned_values_only?(variable, block)

              followed[variable] = true
              [*block, *@writes[variable].flat_map { assigned_items(it.parent, followed) }].uniq(&:object_id)
            end

            def assigned_values_only?(variable, block)
              @assignments_known && @writes.key?(variable) && (block.any? || !@given.key?(variable))
            end

            def assigned_items(write, followed)
              write.is_a?(AST::WriteNode) ? handed_items(write.value.before, followed) : @jumps
            end

            def resolve(items, followed = {}.compare_by_identity)
              items.flat_map do |item|
                next [item] unless item.is_a?(AST::VariableDefinitionNode)
                next [] if followed.key?(item)

                followed[item] = true
                @passing_calls.fetch(item, []).flat_map { resolve(passed_items(it), followed) }
              end.uniq(&:object_id)
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *paths&.filter_map(&:callee)]
            end

            def block_variable(callee)
              return unless callee.is_a?(AST::MethodDefinitionNode)

              callee.block_parameter.first&.variable
            end

            def method_block(node)
              method = enclosing(node, [AST::MethodDefinitionNode])
              block_variable(method) if method
            end

            def enclosing(node, classes)
              node.each_ancestor.find { |ancestor| classes.any? { ancestor.is_a?(it) } }
            end

            def descendants(node)
              children = node.sub_code_blocks.each_value.flat_map(&:to_a)
              [*children, *children.flat_map { descendants(it) }]
            end
          end
        end
      end
    end
  end
end

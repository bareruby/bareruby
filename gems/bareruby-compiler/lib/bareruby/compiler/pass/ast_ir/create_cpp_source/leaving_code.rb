# frozen_string_literal: true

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
            FRAMES = [
              Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode, Compiler::ASTIR::BareRubyAST::ProgramNode
            ].freeze

            def initialize(root, reachable_code)
              @nodes = descendants(root).select { reachable_code.visited?(it) }
              @jumps = @nodes.select { leaves?(it) }
              @leaving = Hash.new { |table, frame| table[frame] = {}.compare_by_identity }.compare_by_identity
              @passing = {}.compare_by_identity
              return unless any?

              collect_targets
              collect_calls
              follow_jumps
              check_targets
            end

            def any? = @jumps.any?

            def leaves?(jump)
              case jump
              when Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::BreakNode
                !jump.running_variable.nil?
              else false
              end
            end

            def number(target) = @numbers.fetch(target)

            def all_targets = @numbers.keys

            # Tells whether a jump may leave the function.
            def left?(function) = @leaving[function].any?

            def target(jump) = jump.target || enclosing(jump, [Compiler::ASTIR::BareRubyAST::ProgramNode])

            # The targets of the jumps that the call may end with.
            def targets(call)
              return [] unless any?

              @passing[call] ||= resolve(items(call)).select { passes?(call, it) }
            end

            # A break ends the call that takes the block, and a return ends the method, the lambda or the program.
            def arrives?(call, target)
              breaks?(target) ? target.parent.equal?(call) : frame(call).equal?(target)
            end

            # Another run of the function of the target may be between the jump and its target.
            def repeated?(target) = @reached.fetch(target).key?(home(target))

            def breaks?(target)
              target.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) &&
                !(target.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end

            def variable(target) = @variables.fetch(target)

            # A block that may run after its target has ended reads the variable to know that.
            def ending?(variable) = @ending.any? { it.equal?(variable) }

            private

            def collect_targets
              @variables = @jumps.to_h { [target(it), it.running_variable] }.compare_by_identity
              @numbers = @variables.keys.each.with_index(1).to_h.compare_by_identity
              @ending = @jumps.reject { it.failures.after.terminal? }.map(&:running_variable).uniq(&:object_id)
            end

            def collect_calls
              @calls = @nodes.select { callees(it).any? }
              @called = @calls.group_by { frame(it) }.compare_by_identity
              @passing_calls = passing_calls
              @assigned = @nodes.grep(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode).map(&:variable)
              @reached = @numbers.keys.to_h { [it, frames_from(home(it))] }.compare_by_identity
            end

            def follow_jumps
              @jumps.each { @leaving[frame(it)][target(it)] = true }
              until (found = @calls.flat_map { passed_on(it) }).empty?
                found.each { |frame, item| @leaving[frame][item] = true }
              end
            end

            # The jumps that the call lets out of the function around it and that the walk has not found before.
            def passed_on(call)
              frame = frame(call)
              items(call).select { goes_on?(call, it) && !@leaving[frame].key?(it) }.map { [frame, it] }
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
              return true unless @numbers.key?(item)

              passes?(call, item) && (repeated?(item) || !home(item).equal?(frame(call)))
            end

            def passes?(call, target)
              return arrives?(call, target) || repeated?(target) if home(target).equal?(frame(call))

              @reached.fetch(target).key?(frame(call))
            end

            def home(target) = breaks?(target) ? frame(target.parent) : target

            def items(call)
              return [call.block_parameter] if call.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode)

              callees(call).flat_map do |callee|
                own = block_variable(callee)
                @leaving[callee].keys.flat_map { it.equal?(own) ? passed_items(call) : [it] }
              end.uniq(&:object_id)
            end

            def passed_items(call)
              block = call.sub_code_blocks[:block]&.after
              case block
              when Compiler::ASTIR::BareRubyAST::BlockNode then @leaving[block].keys
              when Compiler::ASTIR::BareRubyAST::BlockArgumentNode then handed_items(block.expression.before)
              else call.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode) ? [method_block(call)].compact : []
              end
            end

            # The value of any other expression, and of a variable that the method assigns, can be any block.
            def handed_items(value)
              variable = method_block(value)
              return all_targets unless value.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode)

              value.variable.equal?(variable) && !assigned?(variable) ? [variable] : all_targets
            end

            def assigned?(variable) = @assigned.any? { it.equal?(variable) }

            def resolve(items, followed = {}.compare_by_identity)
              items.flat_map do |item|
                next [item] if @numbers.key?(item)
                next [] if followed.key?(item)

                followed[item] = true
                @passing_calls.fetch(item, []).flat_map { resolve(passed_items(it), followed) }
              end.uniq(&:object_id)
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *(chain(paths).filter_map(&:callee) if paths)]
            end

            def block_variable(callee)
              return unless callee.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)

              chain(callee.block_parameter).first&.variable
            end

            def method_block(node)
              method = enclosing(node, [Compiler::ASTIR::BareRubyAST::MethodDefinitionNode])
              block_variable(method) if method
            end

            def frame(node) = enclosing(node, FRAMES)

            def enclosing(node, classes)
              node = node.parent
              node = node.parent until node.nil? || classes.any? { node.is_a?(it) }
              node
            end

            def descendants(node)
              children = node.sub_code_blocks.each_value.flat_map { chain(it) }
              [*children, *children.flat_map { descendants(it) }]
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

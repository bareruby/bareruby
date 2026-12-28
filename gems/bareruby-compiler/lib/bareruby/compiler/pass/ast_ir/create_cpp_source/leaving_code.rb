# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # LeavingCode tells which jumps out of a block may go through each call. The target of a jump is the node that
          # it goes to: the block whose call a break ends, or the method or the lambda that a return ends.
          class LeavingCode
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

            # The targets of the jumps that the call may end with.
            def targets(call)
              return [] unless any?

              @passing[call] ||= items(call).select { passes?(call, it) }
            end

            # A break ends the call that takes the block, and a return ends the method or the lambda.
            def arrives?(call, target)
              breaks?(target) ? target.parent.equal?(call) : frame(call).equal?(target)
            end

            def breaks?(target)
              target.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) &&
                !(target.parent in { callee: { kind: :builtin_def, name: :lambda } })
            end

            private

            def collect_targets
              @numbers = @jumps.map(&:target).uniq(&:object_id).each.with_index(1).to_h.compare_by_identity
            end

            def collect_calls
              @calls = @nodes.select { callees(it).any? }
              @called = @calls.group_by { frame(it) }.compare_by_identity
              @reached = @numbers.keys.to_h { [it, frames_from(home(it))] }.compare_by_identity
            end

            def follow_jumps
              @jumps.each { @leaving[frame(it)][it.target] = true }
              until (found = @calls.flat_map { passed_on(it) }).empty?
                found.each { |frame, item| @leaving[frame][item] = true }
              end
            end

            # The jumps that the call lets out of the function around it and that the walk has not found before.
            def passed_on(call)
              frame = frame(call)
              items(call).select { goes_on?(call, it) && !@leaving[frame].key?(it) }.map { [frame, it] }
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
              passes?(call, item) && !home(item).equal?(frame(call))
            end

            def passes?(call, target)
              return arrives?(call, target) if home(target).equal?(frame(call))

              @reached.fetch(target).key?(frame(call))
            end

            def home(target) = breaks?(target) ? frame(target.parent) : target

            def items(call) = callees(call).flat_map { @leaving[it].keys }.uniq(&:object_id)

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *(chain(paths).filter_map(&:callee) if paths)]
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

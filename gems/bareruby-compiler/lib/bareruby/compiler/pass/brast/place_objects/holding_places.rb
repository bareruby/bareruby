# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "assigned_names"
require_relative "lost_places"
require_relative "object_references"
require_relative "reference_paths"
require_relative "suspended_frames"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Finds which places can still refer to an earlier object when a call in a loop creates the next one.
          # HoldingPlaces stays one class because every kind of place uses the same rules about later assignments.
          class HoldingPlaces # rubocop:disable Metrics/ClassLength
            # These nodes evaluate every operand before they use the first one.
            OPERATORS = [
              Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
              Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
              Compiler::ASTIR::BareRubyAST::ProcCallNode, Compiler::ASTIR::BareRubyAST::PrimitiveCallNode,
              Compiler::ASTIR::BareRubyAST::RaiseExceptionNode, Compiler::ASTIR::BareRubyAST::ArrayNode,
              Compiler::ASTIR::BareRubyAST::RangeNode, Compiler::ASTIR::BareRubyAST::CaseNode,
              Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
            ].freeze

            def initialize(references, keepers, root)
              @references = references
              @keepers = keepers
              @frames = SuspendedFrames.new(root)
              @assigned = AssignedNames.new
              @lost = LostPlaces.new(references, keepers)
            end

            # The places that can refer to one of the objects when the call creates the next one. A place is a base and
            # a path from it. The base is a variable, or a Symbol for the global variables or a class. The result is
            # nil when no fixed number of places can name every reference. The regions can be outside the literals
            # around the call, and crossed tells which of those literals can run after the node that evaluates them.
            def find(call, reached, stored, objects, crossed)
              paths = paths_to(call, objects, crossed)
              return unless paths

              waiting = waiting_values(call).select { |value, _| waits?(value, reached, stored, paths) }
              places = keeping_places(call, reached.keys | stored.keys, waiting, crossed, paths)
              return unless places && waiting.all? { |value, owner| found_again?(call, value, owner, places) }

              places unless @lost.any?(call, crossed, places)
            end

            private

            def paths_to(call, objects, crossed)
              paths = ReferencePaths.new(@references, objects, crossed.empty? ? [] : environments(call))
              paths unless crossed.any? { |literal, lasting| kept_outside?(literal, lasting, paths) }
            end

            def environments(node)
              literal = @keepers.enclosing_frame(node)
              return [] if literal.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) || literal.parent.nil?

              environments = [literal.environment]
              environments << environments.last.outer while environments.last
              environments.compact
            end

            def nameable?(call, variable)
              @keepers.enclosing_frame(variable).equal?(@keepers.enclosing_frame(call)) ||
                environments(call).any? { |environment| environment.variables.any? { it.equal?(variable) } }
            end

            # A value that waits in another frame has no name in the literal.
            def kept_outside?(literal, lasting, paths)
              @frames.refer?(literal, lasting, @keepers.enclosing_frame(literal), paths) do |call|
                waiting_values(call).any? { |value, _| @references.value(value).any? { paths.leads_from?(it) } }
              end
            end

            def keeping_places(call, keepers, waiting, crossed, paths)
              joined(all_places(call, keepers, waiting, paths) + crossed_places(call, keepers, crossed, paths))
            end

            def all_places(call, keepers, waiting, paths)
              variables = variables_in(@keepers.enclosing_frame(call), keepers)
              places = variables.map { variable_places(call, it, waiting, paths) }
              permanent = keepers.any?(Compiler::ASTIR::BareRubyAST::RootNode)
              permanent ? [*places, permanent_places(call, paths)] : places
            end

            def variables_in(frame, keepers)
              variables = keepers.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              variables.select { @keepers.enclosing_frame(it).equal?(frame) }
            end

            def crossed_places(call, keepers, crossed, paths)
              crossed.map { |literal, lasting| outside_places(call, keepers, literal, lasting, paths) }
            end

            def outside_places(call, keepers, literal, lasting, paths)
              frame = @keepers.enclosing_frame(literal)
              variables = variables_in(frame, keepers).select { paths.leads_from_variable?(it) }
              joined(variables.map do |variable|
                next named_places(frame, variable, paths) if nameable?(call, variable)

                [] unless lasting || given?(frame, variable) || @keepers.order(literal).read_after?(literal, variable)
              end)
            end

            def named_places(frame, variable, paths)
              objects = @references.objects_of(variable)
              found = paths.from(objects)
              found = given_paths(frame, variable, found, paths.longer_paths(objects)) if given?(frame, variable)
              found&.map { [variable, it] }
            end

            def joined(places) = places.include?(nil) ? nil : places.flatten(1)

            # A value can come from what keeps the object by a way that the flow does not follow.
            def waits?(value, reached, stored, paths)
              (stored.any? || reached.key?(value)) && @references.value(value).any? { paths.leads_from?(it) }
            end

            # The values that the call uses, and those that the nodes around it evaluate before it and use after it,
            # with the nodes that use them.
            def waiting_values(call)
              frame = @keepers.enclosing_frame(call)
              values = operands(call.sub_code_blocks.values).map { [it, call] }
              node = call
              until node.equal?(frame)
                owner = node.parent
                values.concat(earlier_operands(owner, node).map { [it, owner] }) if OPERATORS.any? { owner.is_a?(it) }
                node = owner
              end
              values
            end

            def earlier_operands(owner, node)
              terminals = owner.sub_code_blocks.take_while { |name, _| name != node.sub_code_block_name }.map(&:last)
              operands(terminals) + operands_before(node)
            end

            def operands(terminals) = terminals.flat_map { operands_before(it) }

            def operands_before(node)
              operands = []
              earlier = node.before
              until earlier.terminal?
                operands << (earlier.is_a?(Compiler::ASTIR::BareRubyAST::ArgumentNode) ? earlier.value.before : earlier)
                earlier = earlier.before
              end
              operands
            end

            # The value comes from the variables that it reads and from what they keep, so the places name it as long as
            # nothing assigns those before the call.
            def found_again?(call, value, owner, places)
              return false if variables_read(value).any? { assigned?(call, owner, it) }

              names = places.flat_map(&:last).map { it.is_a?(Integer) ? :element : it }
              !names.intersect?(@assigned.of(owner, running_calls(call, owner)))
            end

            # Anything can assign a variable outside the frame.
            def assigned?(call, owner, variable)
              writes?(owner, variable) || @keepers.order(call).assigned_in_literal?(variable) ||
                !@keepers.enclosing_frame(variable).equal?(@keepers.enclosing_frame(call))
            end

            def running_calls(call, owner)
              calls = [call]
              calls << calls.last.parent until calls.last.equal?(owner)
              calls
            end

            def variables_read(node)
              return [node.variable] if node.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode)

              node.sub_code_blocks.values.flat_map do |terminal|
                variables = []
                child = terminal.after
                until child.terminal?
                  variables.concat(variables_read(child))
                  child = child.after
                end
                variables
              end
            end

            def writes?(node, variable)
              return true if node in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable: ^variable]

              node.sub_code_blocks.each_value.any? do |terminal|
                child = terminal.after
                child = child.after until child.terminal? || writes?(child, variable)
                !child.terminal?
              end
            end

            def variable_places(call, variable, waiting, paths)
              objects = @references.objects_of(variable)
              frame = @keepers.enclosing_frame(call)
              read = waiting.any? { |value, _| variables_read(value).include?(variable) } ||
                     @keepers.order(call).read_after?(call, variable)
              found = read ? paths.from(objects) : []
              found = given_paths(frame, variable, found, paths.longer_paths(objects)) if given?(frame, variable)
              found&.map { [variable, it] }
            end

            # A caller can read an object that it gave to the frame later, so a path from self or a parameter always
            # counts, but the object that the caller gave is never one that the call created. An assignment to the
            # parameter leaves no name for what the caller gave.
            def given_paths(frame, variable, found, further)
              return further unless writes?(frame, variable)

              found if further == []
            end

            def given?(frame, variable)
              return false if frame.parent.nil?

              scope = frame.body.after
              return true if variable.name == :self && variable.equal?(scope.variables.after)

              terminals = [frame.positional_parameters, frame.keyword_parameters, frame.block_parameter]
              terminals.any? { |terminal| parameter?(terminal, variable) }
            end

            def parameter?(terminal, variable)
              parameter = terminal.after
              parameter = parameter.after until parameter.terminal? || parameter.variable.equal?(variable)
              !parameter.terminal?
            end

            # The program can read these places at any time. Only self can name the main object.
            def permanent_places(call, paths)
              places = @references.permanent_objects.select { paths.leads_from?(it) }.map do |object|
                found = paths.longer_paths([object])
                base = permanent_base(call, object, found)
                found.map { [base, it] } if base && found
              end
              joined(places)
            end

            def permanent_base(call, object, found)
              return main_variable(call) if object == ObjectReferences::MAIN

              # Only a constant can name a class, and the variables of the class need none.
              named = @references.class_constant(object) || found.to_a.none? { |name, _| name.match?(/\A@[^@]/) }
              object if named
            end

            def main_variable(call)
              variable = @references.self_variable(call)
              variable if @references.objects_of(variable) == [ObjectReferences::MAIN] && nameable?(call, variable)
            end
          end
        end
      end
    end
  end
end

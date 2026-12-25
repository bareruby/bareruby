# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "assigned_names"
require_relative "object_references"
require_relative "reference_paths"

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
              Compiler::ASTIR::BareRubyAST::RangeNode, Compiler::ASTIR::BareRubyAST::CaseNode
            ].freeze

            def initialize(references, keepers)
              @references = references
              @keepers = keepers
              @assigned = AssignedNames.new
            end

            # The places that can refer to one of the objects when the call creates the next one. A place is a base and
            # a path from it. The base is a variable, or a Symbol for the global variables or a class. The result is
            # nil when no fixed number of places can name every reference.
            def find(call, reached, stored, objects)
              paths = ReferencePaths.new(@references, objects)
              waiting = waiting_values(call).select { |value, _| waits?(value, reached, stored, paths) }
              places = joined(all_places(call, reached.keys | stored.keys, waiting, paths))
              places if places && waiting.all? { |value, owner| found_again?(call, value, owner, places) }
            end

            private

            def all_places(call, keepers, waiting, paths)
              variables = keepers.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              places = variables.map { variable_places(call, it, waiting, paths) }
              permanent = keepers.any?(Compiler::ASTIR::BareRubyAST::RootNode)
              permanent ? [*places, permanent_places(call, paths)] : places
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
              order = @keepers.order(call)
              return false if variables_read(value).any? { writes?(owner, it) || order.assigned_in_literal?(it) }

              names = places.flat_map(&:last).map { it.is_a?(Integer) ? :element : it }
              !names.intersect?(@assigned.of(owner, running_calls(call, owner)))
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
              read = waiting.any? { |value, _| variables_read(value).include?(variable) } ||
                     @keepers.order(call).read_after?(call, variable)
              found = read ? paths.from(objects) : []
              found = given_paths(call, variable, found, paths.longer_paths(objects)) if given?(call, variable)
              found&.map { [variable, it] }
            end

            # A caller can read an object that it gave to the frame later, so a path from self or a parameter always
            # counts, but the object that the caller gave is never one that the call created. An assignment to the
            # parameter leaves no name for what the caller gave.
            def given_paths(call, variable, found, further)
              return further unless writes?(@keepers.enclosing_frame(call), variable)

              found if further == []
            end

            def given?(call, variable)
              frame = @keepers.enclosing_frame(call)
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
              variable if @references.objects_of(variable) == [ObjectReferences::MAIN]
            end
          end
        end
      end
    end
  end
end

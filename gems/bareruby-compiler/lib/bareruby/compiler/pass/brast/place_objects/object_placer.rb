# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # ObjectPlacer stays one class because the search for the returned and stored parameters and the placement of
          # the regions follow a value through the same tables.
          class ObjectPlacer # rubocop:disable Metrics/ClassLength
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses].freeze
            # A value of these types is not a reference, so reading it out of an object does not keep the object.
            VALUE_TYPES = %w[Bool Float Symbol never nil Int8 Int16 Int32 Int64 UInt8 UInt16 UInt32 UInt64].freeze

            def initialize(root)
              @root = root
              @reads = {}.compare_by_identity
              @sources = []
              @reaching = {}.compare_by_identity
              @stored = {}.compare_by_identity
              @sites = []
            end

            def place
              collect(@root)
              find_flows
              @sites.each { place_region(it, innermost_chain([it, *flow(it).first])) }
              nil
            end

            private

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one traversal fills every table that the placement reads
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one traversal fills every table that the placement reads
            def collect(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then (@reads[node.variable] ||= []) << node
              when Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode
                (@reads[self_variable(node)] ||= []) << node if reference?(node.type)
              when Compiler::ASTIR::BareRubyAST::PrimitiveCallNode
                (@reads[self_variable(node)] ||= []) << node if node.name == :array_element
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode
                @sources.concat(parameter_variables(node))
              when Compiler::ASTIR::BareRubyAST::ScopeNode
                @sources << node.variables.after if node.variables.after in { name: :self }
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode
                @sources << node
                (@reads[self_variable(node)] ||= []) << node unless receiver(node)
                @sites << node if creates?(node)
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
                   Compiler::ASTIR::BareRubyAST::ProcCallNode, Compiler::ASTIR::BareRubyAST::ArrayNode
                @sources << node
              end
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child)
                  child = child.after
                end
              end
            end

            def reference?(type) = !type.nil? && !VALUE_TYPES.include?(type.to_s.delete_suffix("?"))

            def receiver(call)
              return unless call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && !call.receiver.after.terminal?

              call.receiver.before
            end

            def creates?(call)
              return false unless call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) && call.callee

              call.callee.body.after.sub_code_blocks[:body]&.before.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
            end

            def self_variable(node)
              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              scope.variables.after
            end

            def parameter_variables(method)
              variables = []
              [method.positional_parameters, method.keyword_parameters].each do |terminal|
                parameter = terminal.after
                until parameter.terminal?
                  variables << parameter.variable
                  parameter = parameter.after
                end
              end
              variables
            end

            # An object stored in a container is read wherever the container is read, so a value also flows to every
            # source that the container can come from. The search repeats until no source reaches more.
            def find_flows
              loop do
                size = flows_size
                @sources.each do |source|
                  _, reached, containers = flow(source)
                  reached.each_key { (@reaching[it] ||= {}.compare_by_identity)[source] = true }
                  @stored[source] = containers
                end
                break if flows_size == size
              end
            end

            def flows_size = [@reaching, @stored].sum { |table| table.each_value.sum(&:size) }

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop follows the value until it reaches no new node
            def flow(start)
              positions = []
              reached = {}.compare_by_identity
              stored = {}.compare_by_identity
              queue = [start]
              until queue.empty?
                carrier = queue.shift
                next if reached.key?(carrier)

                reached[carrier] = true
                read, carriers, containers = destinations(carrier)
                positions.concat(read)
                queue.concat(carriers, containers)
                containers.flat_map { @reaching.fetch(it, {}).keys }.each do |source|
                  stored[source] = true if source.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
                  queue << source
                end
              end
              [positions, reached, stored]
            end

            def destinations(carrier)
              case carrier
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then [[], [], []]
              when Compiler::ASTIR::BareRubyAST::VariableDefinitionNode then variable_destinations(carrier)
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode
                read, carriers = value_destinations(carrier)
                [read, carriers, pass(carrier, nil).last]
              else value_destinations(carrier)
              end
            end

            def variable_destinations(variable)
              reads = @reads.fetch(variable, [])
              calls, values = reads.partition do |read|
                read.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) || read.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode)
              end
              passed = calls.map { pass(it, nil) }
              [reads, values + passed.flat_map(&:first), passed.flat_map(&:last)]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every position of a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every position of a value
            def value_destinations(node)
              owner = node.parent
              name = node.sub_code_block_name
              return [[], [], []] unless node.after.terminal? || ELEMENT_CHAINS.include?(name)

              case [owner, name]
              in [Compiler::ASTIR::BareRubyAST::ScopeNode, :body]
                [[], [owner.parent].grep(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode), []]
              in [Compiler::ASTIR::BareRubyAST::ReturnNode[
                    target: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode => method
                  ], _]
                [[], [method], []]
              in [
                Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                  Compiler::ASTIR::BareRubyAST::ForNode, :statements
              ] | [
                Compiler::ASTIR::BareRubyAST::NextNode[
                  target: Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                          Compiler::ASTIR::BareRubyAST::ForNode
                ], _
              ]
                [[], [], []]
              in [_, :predicate | :conditions] then [[owner], [], []]
              in [Compiler::ASTIR::BareRubyAST::WhenNode, :statements] then [[owner.parent], [owner.parent], []]
              in [Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode, _]
                [[owner.target], [owner.target], []]
              in [Compiler::ASTIR::BareRubyAST::WriteNode, :value]
                case owner.target.after
                in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:]
                  [[owner], [owner, variable], []]
                in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
                  [[owner], [owner], [self_variable(owner)]]
                else [[owner], [owner], []]
                end
              in [Compiler::ASTIR::BareRubyAST::ParameterNode, _] then [[], [owner.variable], []]
              in [Compiler::ASTIR::BareRubyAST::CallNode, :receiver] then [[owner], *pass(owner, nil)]
              in [Compiler::ASTIR::BareRubyAST::ArgumentNode, _] then [[owner.parent], *pass(owner.parent, owner)]
              else [[owner], [owner], []]
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method covers every call that passes a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method covers every call that passes a value
            def pass(call, argument)
              methods =
                case call
                in Compiler::ASTIR::BareRubyAST::CallNode then [call.callee, call.nil_callee]
                in Compiler::ASTIR::BareRubyAST::SuperNode | Compiler::ASTIR::BareRubyAST::NewInstanceNode
                  [call.callee]
                in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode[name: :array_store]
                  return [[call], [self_variable(call)]]
                else return [[call], []]
                end
              returned = false
              containers = []
              methods.compact.each do |method|
                next if method.body.after.terminal?

                gives_reference = reference?(method.return_variable.type)
                passed_variables(call, method, argument).each do |variable|
                  returned ||= gives_reference && @reaching.fetch(method, {}).key?(variable)
                  containers.concat(@stored.fetch(variable, {}).keys.flat_map { passed_values(call, method, it) })
                end
              end
              if call in Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true]
                returned = argument&.after&.terminal?
              end
              returned = false if call.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
              [returned ? [call] : [], containers]
            end

            def passed_variables(call, method, argument)
              return [method.body.after.variables.after] unless argument
              return [argument.parameter].compact if method.equal?(call.callee)

              # The tree keeps no parameter of nil_callee for an argument, so the argument can be any parameter.
              parameter_variables(method)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method finds the receiver and the arguments of every call
            def passed_values(call, method, variable)
              if variable.equal?(method.body.after.variables.after)
                return [call] if call.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)

                return [receiver(call) || self_variable(call)]
              end
              values = []
              argument = call.arguments.after
              until argument.terminal?
                values << argument.value.before if !method.equal?(call.callee) || argument.parameter.equal?(variable)
                argument = argument.after
              end
              values
            end

            def innermost_chain(nodes)
              chains = nodes.map { [] }
              nodes.zip(chains) do |node, terminals|
                until node.parent.nil?
                  terminals << node.parent.sub_code_blocks.fetch(node.sub_code_block_name)
                  node = node.parent
                end
              end
              chains.reduce(:&).first
            end

            def place_region(site, terminal)
              parameter = region_parameter(site.callee)
              region = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: site.span, name: nil)
              region.type = parameter.type
              following = terminal.after
              following = following.after while following.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              following.insert_before(region)
              argument = Compiler::ASTIR::BareRubyAST::RegionArgumentNode.new(span: site.span, parameter:, region:)
              site.region_arguments.insert_before(argument)
            end

            def region_parameter(method)
              new_instance = method.body.after.body.before
              new_instance.region ||= begin
                parameter = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: new_instance.span, name: nil)
                parameter.type = method.return_variable.type
                method.region_parameters.insert_before(parameter)
                parameter
              end
            end
          end
        end
      end
    end
  end
end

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

            # rubocop:disable-next Metrics/MethodLength -- one line makes each table that the placement reads
            def initialize(root)
              @root = root
              @reads = {}.compare_by_identity
              @sources = []
              @reaching = {}.compare_by_identity
              @stored = {}.compare_by_identity
              @permanent = {}.compare_by_identity
              @calls = []
              @kept = {}.compare_by_identity
              @origins = {}.compare_by_identity
              @passed = {}.compare_by_identity
              @callees = {}.compare_by_identity
            end

            def place
              collect(@root)
              @calls.each { (@callees[enclosing_method(it)] ||= []).concat(methods_called(it)) }
              find_flows
              pass_regions
              each_region { |call, parameter| place_region(call, parameter) }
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
                if node.variables.after in { name: :self, type: }
                  @sources << node.variables.after
                  permanent = enclosing_method(node).nil? || type.to_s.start_with?("#<Class:")
                  @permanent[node.variables.after] = true if permanent
                end
              when Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::ClassVariableReadNode, Compiler::ASTIR::BareRubyAST::ConstantReadNode
                @sources << node
                @permanent[node] = true
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode
                @sources << node
                (@reads[self_variable(node)] ||= []) << node unless receiver(node)
                @calls << node
                add_created_region(node.callee) if creates?(node)
              when Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
                   Compiler::ASTIR::BareRubyAST::ProcCallNode, Compiler::ASTIR::BareRubyAST::ArrayNode
                @sources << node
                @calls << node if node.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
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
              return false unless call.callee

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
                  _, reached, containers = flow([source], [])
                  reached.each_key { (@reaching[it] ||= {}.compare_by_identity)[source] = true }
                  @stored[source] = containers
                end
                @calls.each { @permanent[it] = true if gives_permanent?(it) }
                break if flows_size == size
              end
            end

            def flows_size = @permanent.size + [@reaching, @stored].sum { |table| table.each_value.sum(&:size) }

            def gives_permanent?(call)
              methods_called(call).any? { |method| @reaching.fetch(method, {}).each_key.any? { @permanent.key?(it) } }
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop follows the values until they reach no new node
            def flow(values, containers)
              positions = []
              reached = {}.compare_by_identity
              stored = {}.compare_by_identity
              values += store(containers, stored)
              until values.empty?
                carrier = values.shift
                next if reached.key?(carrier)

                reached[carrier] = true
                read, carriers, containers = destinations(carrier)
                positions.concat(read)
                values.concat(carriers, store(containers, stored))
              end
              [positions, reached, stored]
            end

            # Records what keeps a value stored in the containers, and gives what the containers can come from.
            def store(containers, stored)
              containers.flat_map do |container|
                sources = @reaching.fetch(container, {}).keys
                permanent, others = [container, *sources].partition { it.equal?(@root) || @permanent.key?(it) }
                stored[@root] = true if permanent.any?
                others.each { stored[it] = true if keeps?(it) }
                others + permanent.reject { it.equal?(@root) }
              end
            end

            # The caller gives the region of the object that a NewInstanceNode creates, so the caller also gives the
            # regions of what the object stores.
            def keeps?(source)
              source.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode) ||
                source.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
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
              in [
                Compiler::ASTIR::BareRubyAST::WriteNode | Compiler::ASTIR::BareRubyAST::OrWriteNode |
                  Compiler::ASTIR::BareRubyAST::AndWriteNode, :value
              ]
                case owner.target.after
                in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:]
                  [[owner], [owner, variable], []]
                in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode
                  [[owner], [owner], [self_variable(owner)]]
                in Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode |
                   Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode |
                   Compiler::ASTIR::BareRubyAST::ConstantTargetNode
                  [[owner], [owner], [@root]]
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

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the receiver and the arguments of every call
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the receiver and the arguments of every call
            def passed_values(call, method, variable)
              return [@root] if variable.equal?(@root)
              return [] unless variable.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)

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

            def innermost_chain(nodes) = nodes.map { enclosing_chains(it) }.reduce(:&).first

            def enclosing_chains(node)
              terminals = []
              until node.parent.nil?
                terminals << node.parent.sub_code_blocks.fetch(node.sub_code_block_name)
                node = node.parent
                next unless method_parameter?(node)

                # The default value of a parameter is evaluated before the first statement of the method.
                node = node.parent.body.after
                terminals.replace([node.body])
              end
              terminals
            end

            def method_parameter?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::ParameterNode) &&
                node.parent.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
            end

            def add_created_region(method)
              new_instance = method.body.after.body.before
              return if new_instance.region

              new_instance.region = add_region_parameter(method, new_instance.span, method.return_variable.type)
              @kept[new_instance.region] = { method => true }.compare_by_identity
            end

            def add_region_parameter(method, span, type)
              parameter = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span:, name: nil)
              parameter.type = type
              method.region_parameters.insert_before(parameter)
              parameter
            end

            # A region that a method takes adds a region to every call of the method, and the caller can take that one
            # from its own caller. The search repeats until no method takes more.
            def pass_regions
              created = @calls.grep(Compiler::ASTIR::BareRubyAST::NewInstanceNode).select(&:region)
              created.each { @kept[it.region].merge!(flow([it], []).last) }
              loop do
                size = @kept.each_value.sum(&:size)
                each_region { |call, parameter| keep_region(call, parameter) }
                break if @kept.each_value.sum(&:size) == size
              end
            end

            def each_region
              @calls.each do |call|
                methods_called(call).each do |method|
                  parameter = method.region_parameters.after
                  until parameter.terminal?
                    yield call, parameter
                    parameter = parameter.after
                  end
                end
              end
            end

            def methods_called(call)
              methods = [call.callee]
              methods << call.nil_callee if call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode)
              methods.compact
            end

            def keep_region(call, parameter)
              method = enclosing_method(call)
              _, reached, stored = region_flow(call, parameter)
              return if method.nil? || (stored.empty? && !reached.key?(method))

              passed = passed_region(call, method, parameter)
              @kept[passed].merge!(stored)
              @kept[passed][method] = true if reached.key?(method)
            end

            def enclosing_method(node)
              node = node.parent until node.nil? || node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              node
            end

            def region_flow(call, parameter)
              method = parameter.parent
              kept = @kept.fetch(parameter)
              containers = kept.keys.flat_map { passed_values(call, method, it) }
              flow(kept.key?(method) && gives_return_value?(call) ? [call] : [], containers)
            end

            def gives_return_value?(call)
              case call
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode |
                 Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true]
                false
              else true
              end
            end

            # A recursive call passes a region that the method around it already takes, because a new region for every
            # call would add region parameters without end.
            def passed_region(call, method, parameter)
              passed = (@passed[call] ||= {}.compare_by_identity)
              passed[parameter] ||=
                origin_region(method, parameter) || shared_region(method, parameter) ||
                add_region_parameter(method, call.span, parameter.type).tap do |added|
                  @origins[added] = parameter
                  @kept[added] = {}.compare_by_identity
                end
            end

            def origin_region(method, parameter)
              parameter = @origins[parameter] until parameter.nil? || parameter.parent.equal?(method)
              parameter
            end

            # The calls of one recursion pass one region, so a method that takes one of two branches needs only one.
            def shared_region(method, parameter)
              return unless calls_method?(parameter.parent, method)

              @origins.each { |added, origin| return added if origin.equal?(parameter) && added.parent.equal?(method) }
              nil
            end

            def calls_method?(caller, method)
              visited = {}.compare_by_identity
              callers = [caller]
              until callers.empty?
                current = callers.shift
                next if visited.key?(current)

                visited[current] = true
                callers.concat(@callees.fetch(current, []))
                return true if callers.any? { it.equal?(method) }
              end
              false
            end

            def place_region(call, parameter)
              region = @passed.dig(call, parameter) || declare_region(call, parameter)
              argument = Compiler::ASTIR::BareRubyAST::RegionArgumentNode.new(span: call.span, parameter:, region:)
              call.region_arguments.insert_before(argument)
            end

            def declare_region(call, parameter)
              region = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: call.span, name: nil)
              region.type = parameter.type
              positions, _, stored = region_flow(call, parameter)
              terminal = stored.key?(@root) ? @root.programs : innermost_chain([call, *positions])
              following = terminal.after
              following = following.after while following.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              following.insert_before(region)
              region
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../../../pass"
require_relative "node_roles"
require_relative "object_references"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # PlacementSites stays one class because one traversal fills its tables.
          class PlacementSites # rubocop:disable Metrics/ClassLength
            attr_reader :root, :order, :reads, :sources, :calls, :clauses, :retried, :raises, :created, :permanent,
                        :takers

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the later steps read
            def initialize(root, running_raises)
              @root = root
              @running_raises = running_raises
              @order = {}.compare_by_identity
              @reads = {}.compare_by_identity
              @subjects = {}.compare_by_identity
              @supers = {}.compare_by_identity
              @sources = []
              @calls = []
              @clauses = {}.compare_by_identity
              @retried = {}.compare_by_identity
              @raises = []
              @literals = []
              @variables = {}.compare_by_identity
              @results = {}.compare_by_identity
              @created = {}.compare_by_identity
              @captors = {}.compare_by_identity
              @callees = {}.compare_by_identity
              @callers = {}.compare_by_identity
              @permanent = {}.compare_by_identity
              @takers = {}.compare_by_identity
            end

            def collect
              collect_node(@root)
              find_captors
              find_callees
              self
            end

            def reads_of(variable) = @reads.fetch(variable, [])

            # The arguments of === that take the value of the case.
            def subjects_of(case_node) = @subjects.fetch(case_node, [])

            # The supers that hand on the block of the variable.
            def supers_of(variable) = @supers.fetch(variable, [])

            def clauses_of(variable) = @clauses.fetch(variable, [])

            def captors_of(node) = @captors.fetch(node, [])

            def results_of(variable) = @results.fetch(variable, [])

            # The raises and the calls whose exception the clause takes, or that no clause around them takes for nil.
            def handled_by(clause) = @handled.fetch(clause, [])

            def variables_in(method) = @variables.fetch(method, [])

            def callees_of(caller) = @callees.fetch(caller, [])

            def callers_of(definition) = @callers.fetch(definition, [])

            # Whether a run of the caller can run the method, by itself or through the methods and the blocks it calls.
            def calls_method?(caller, method)
              visited = {}.compare_by_identity
              callers = [caller]
              until callers.empty?
                current = callers.shift
                next if visited.key?(current)

                visited[current] = true
                callers.concat(callees_of(current))
                return true if callers.any? { it.equal?(method) }
              end
              false
            end

            private

            def find_callees
              @calls.each do |call|
                callees = NodeRoles.methods_called(call)
                (@callees[NodeRoles.definition(call)] ||= []).concat(callees)
                callees.each { (@callers[it] ||= []) << call }
              end
              @handled = (@raises | @calls).group_by { handling_clause(it) }.compare_by_identity
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one traversal fills every table that the placement reads
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one traversal fills every table that the placement reads
            def collect_node(node)
              @order[node] = @order.size
              case node
              when AST::VariableDefinitionNode
                (@variables[NodeRoles.enclosing_method(node)] ||= []) << node
              when AST::LocalVariableReadNode then (@reads[node.variable] ||= []) << node
              when AST::CaseSubjectNode then (@subjects[NodeRoles.subject_case(node)] ||= []) << node
              when AST::InstanceVariableReadNode
                (@reads[node.enclosing_self_variable] ||= []) << node if ObjectReferences.reference?(node.type)
              when AST::PrimitiveCallNode
                (@reads[node.enclosing_self_variable] ||= []) << node if node.name == :array_element
              when AST::RaiseExceptionNode
                @raises << node if @running_raises.include?(node)
                if node.exception_class
                  @sources << node
                  add_raised_region(node)
                end
              when AST::RescueNode
                # A clause without a class takes no exception.
                if node.variable && node.exception_class
                  @sources << node.variable
                  (@clauses[node.variable] ||= []) << node
                end
              when AST::RetryNode
                @retried[node.target] = true unless NodeRoles.in_unused_clause?(node)
              when AST::MethodDefinitionNode
                @sources.concat(NodeRoles.parameter_variables(node), NodeRoles.block_variables(node))
              when AST::ScopeNode
                if node.variables.after in { name: :self, type: }
                  @sources << node.variables.after
                  permanent = NodeRoles.enclosing_method(node).nil? || (type && AST::TypeName.singleton?(type))
                  @permanent[node.variables.after] = true if permanent
                end
              when AST::GlobalVariableReadNode, AST::ClassVariableReadNode, AST::ConstantReadNode
                @sources << node
                @permanent[node] = true
              when AST::CallNode, AST::SuperNode
                @sources << node
                (@reads[node.enclosing_self_variable] ||= []) << node unless NodeRoles.receiver(node)
                @calls << node
                NodeRoles.handed_block_variables(node).each { (@supers[it] ||= []) << node }
                add_created_region(node.callee) if creates?(node)
              when AST::EmbeddedStatementsNode, AST::FailureNode
                @calls << node
              when AST::EnvironmentNode
                @calls << node
                add_environment_region(node)
              when AST::BlockNode, AST::LambdaNode
                @literals << node
                @sources.push(node, *NodeRoles.parameter_variables(node), *NodeRoles.block_variables(node))
              when AST::NewInstanceNode, AST::YieldNode, AST::ProcCallNode
                @sources << node
                @calls << node
                (@results[NodeRoles.closure(node)] ||= []) << node if node.block_call?
              when AST::ArrayNode, AST::RangeNode
                @sources << node
                # A literal in a method that nothing calls has no type and creates no object.
                add_literal_region(node, node.type) if node.type
              when AST::InterpolatedStringNode
                @sources << node
                add_literal_region(node, :String)
              end
              node.sub_code_blocks.each_value { |terminal| terminal.each { collect_node(it) } }
            end

            def creates?(call)
              return false unless call.callee

              call.callee.body.after.sub_code_blocks[:body]&.before.is_a?(AST::NewInstanceNode)
            end

            # A literal refers to its environment and to the environments around that one, so whatever refers to the
            # literal also refers to them and to the variables in them.
            def find_captors
              @literals.each do |literal|
                environment = literal.environment
                while environment
                  [environment, *environment.variables].each { (@captors[it] ||= []) << literal }
                  environment = environment.outer
                end
              end
            end

            def handling_clause(node)
              until node.frame? || node.parent.nil?
                name = node.sub_code_block_name
                node = node.parent
                return node if node.is_a?(AST::RescueNode) && name == :statements
              end
            end

            def add_created_region(method)
              new_instance = method.body_scope.body.before
              return if new_instance.region

              # Not the type of the value of new, which is never when initialize never returns.
              type = AST::TypeName.class_of_singleton(new_instance.enclosing_self_variable.type)
              new_instance.region = NodeRoles.make_region(new_instance.span, type)
              @created[new_instance.region] = new_instance
              @takers[new_instance.region] = method
            end

            def add_environment_region(environment)
              region = NodeRoles.make_region(environment.span, :"Environment{#{environment.number}}")
              @created[region] = environment
              @takers[region] = environment
            end

            def add_literal_region(literal, type)
              @calls << literal
              region = NodeRoles.make_region(literal.span, type)
              @created[region] = literal
              @takers[region] = literal
            end

            def add_raised_region(raise_node)
              @calls << raise_node
              region = NodeRoles.make_region(raise_node.span, raise_node.exception_class)
              @created[region] = raise_node
              @takers[region] = raise_node
            end
          end
        end
      end
    end
  end
end

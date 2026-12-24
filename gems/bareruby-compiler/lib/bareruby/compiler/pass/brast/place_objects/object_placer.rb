# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # ObjectPlacer stays one class because the search for the returned parameters and the placement of the
          # regions follow a value through the same tables.
          class ObjectPlacer # rubocop:disable Metrics/ClassLength
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses].freeze

            def initialize(root)
              @root = root
              @reads = {}.compare_by_identity
              @returned = {}.compare_by_identity
              @sites = []
            end

            def place
              collect(@root)
              find_returned
              @sites.each { place_region(it, innermost_chain([it, *flow([it]).first])) }
              nil
            end

            private

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one traversal fills every table that the placement reads
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one traversal fills every table that the placement reads
            def collect(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then (@reads[node.variable] ||= []) << node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then @returned[node] = [] if node.kind == :def
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode
                if node.sub_code_blocks[:receiver].nil? || node.receiver.after.terminal?
                  scope = node.parent
                  until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) &&
                        (scope.variables.after in { name: :self })
                    scope = scope.parent
                    scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                  end
                  (@reads[scope.variables.after] ||= []) << node
                end
                body = node.callee.body.after.sub_code_blocks[:body] if node.callee
                creates = node.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) &&
                          body&.before.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
                @sites << node if creates
              end
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child)
                  child = child.after
                end
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop repeats the search until no method returns more variables
            def find_returned
              loop do
                count = @returned.values.sum(&:size)
                @returned.each_key do |method|
                  variables = [method.body.after.variables.after]
                  [method.positional_parameters, method.keyword_parameters].each do |terminal|
                    parameter = terminal.after
                    until parameter.terminal?
                      variables << parameter.variable
                      parameter = parameter.after
                    end
                  end
                  @returned[method] = variables.select { returns?(method, it) }
                end
                break if @returned.values.sum(&:size) == count
              end
            end

            def returns?(method, variable) = flow([variable]).last.any? { it.equal?(method) }

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one loop follows the value until it reaches no new node
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one loop follows the value until it reaches no new node
            def flow(starts)
              positions = []
              methods = []
              visited = {}.compare_by_identity
              queue = starts.dup
              until queue.empty?
                carrier = queue.shift
                next if visited.key?(carrier)

                visited[carrier] = true
                if carrier.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
                  reads = @reads.fetch(carrier, [])
                  positions.concat(reads)
                  queue.concat(reads.select do |read|
                    read.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableReadNode) ||
                      @returned.fetch(read.callee, []).any? { it.name == :self }
                  end)
                else
                  position, carriers, variable, method = destinations(carrier)
                  positions << position if position
                  methods << method if method
                  queue.concat(carriers, [variable].compact)
                end
              end
              [positions, methods]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every position of a value
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every position of a value
            def destinations(node)
              owner = node.parent
              name = node.sub_code_block_name
              return [nil, [], nil, nil] unless node.after.terminal? || ELEMENT_CHAINS.include?(name)

              case [owner, name]
              in [Compiler::ASTIR::BareRubyAST::ScopeNode, :body] then [nil, [], nil, owner.parent]
              in [Compiler::ASTIR::BareRubyAST::ReturnNode[
                    target: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode => method
                  ], _]
                [nil, [], nil, method]
              in [
                Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                  Compiler::ASTIR::BareRubyAST::ForNode, :statements
              ] | [
                Compiler::ASTIR::BareRubyAST::NextNode[
                  target: Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                          Compiler::ASTIR::BareRubyAST::ForNode
                ], _
              ]
                [nil, [], nil, nil]
              in [_, :predicate | :conditions] then [owner, [], nil, nil]
              in [Compiler::ASTIR::BareRubyAST::WhenNode, :statements] then [owner.parent, [owner.parent], nil, nil]
              in [Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode, _]
                [owner.target, [owner.target], nil, nil]
              in [Compiler::ASTIR::BareRubyAST::WriteNode, :value]
                target = owner.target.after
                local = target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)
                [owner, [owner], (target.variable if local), nil]
              in [Compiler::ASTIR::BareRubyAST::ParameterNode, _] then [nil, [], owner.variable, nil]
              in [Compiler::ASTIR::BareRubyAST::CallNode, :receiver]
                returned = !owner.attribute_write && @returned.fetch(owner.callee, []).any? { it.name == :self }
                [owner, returned ? [owner] : [], nil, nil]
              in [Compiler::ASTIR::BareRubyAST::ArgumentNode, _]
                call = owner.parent
                carried =
                  case call
                  in Compiler::ASTIR::BareRubyAST::NewInstanceNode then false
                  in Compiler::ASTIR::BareRubyAST::CallNode[attribute_write: true] then owner.after.terminal?
                  in Compiler::ASTIR::BareRubyAST::CallNode | Compiler::ASTIR::BareRubyAST::SuperNode
                    # The tree keeps no parameter of nil_callee for an argument, so any returned variable counts.
                    @returned.fetch(call.callee, []).any? { it.equal?(owner.parameter) } ||
                    (call.is_a?(Compiler::ASTIR::BareRubyAST::CallNode) &&
                      @returned.fetch(call.nil_callee, []).any?)
                  else true
                  end
                [call, carried ? [call] : [], nil, nil]
              else [owner, [owner], nil, nil]
              end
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

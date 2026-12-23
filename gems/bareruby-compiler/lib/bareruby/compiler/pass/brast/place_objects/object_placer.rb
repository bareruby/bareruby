# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          class ObjectPlacer
            ELEMENT_CHAINS = %i[elements conditions rescue_clauses].freeze

            def initialize(root)
              @root = root
              @reads = {}.compare_by_identity
              @sites = []
            end

            def place
              collect(@root)
              @sites.each { place_region(it, innermost_chain([it, *flow([it])])) }
              nil
            end

            private

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength -- one traversal fills every table that the placement reads
            def collect(node)
              case node
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then (@reads[node.variable] ||= []) << node
              in Compiler::ASTIR::BareRubyAST::CallNode[callee: Compiler::ASTIR::BareRubyAST::MethodDefinitionNode]
                body = node.callee.body.after.sub_code_blocks[:body]
                @sites << node if body&.before.is_a?(Compiler::ASTIR::BareRubyAST::NewInstanceNode)
              else nil
              end
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child)
                  child = child.after
                end
              end
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop follows the value until it reaches no new node
            def flow(starts)
              positions = []
              visited = {}.compare_by_identity
              queue = starts.dup
              until queue.empty?
                node = queue.shift
                next if visited.key?(node)

                visited[node] = true
                position, carriers, variable = destinations(node)
                positions << position
                reads = @reads.fetch(variable, [])
                positions.concat(reads)
                queue.concat(carriers, reads)
              end
              positions.compact
            end

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case covers every position of a value
            # rubocop:disable-next Metrics/PerceivedComplexity -- one case covers every position of a value
            def destinations(node)
              owner = node.parent
              name = node.sub_code_block_name
              return [nil, [], nil] unless node.after.terminal? || ELEMENT_CHAINS.include?(name)

              case [owner, name]
              in [Compiler::ASTIR::BareRubyAST::ScopeNode, :body] | [
                Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                  Compiler::ASTIR::BareRubyAST::ForNode, :statements
              ] | [
                Compiler::ASTIR::BareRubyAST::NextNode[
                  target: Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode |
                          Compiler::ASTIR::BareRubyAST::ForNode
                ], _
              ]
                [nil, [], nil]
              in [_, :predicate | :conditions] | [Compiler::ASTIR::BareRubyAST::CallNode, :receiver]
                [owner, [], nil]
              in [Compiler::ASTIR::BareRubyAST::WhenNode, :statements] then [owner.parent, [owner.parent], nil]
              in [Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode, _]
                [owner.target, [owner.target], nil]
              in [Compiler::ASTIR::BareRubyAST::WriteNode, :value]
                target = owner.target.after
                local = target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)
                [owner, [owner], (target.variable if local)]
              else [owner, [owner], nil]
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
              region = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: site.span, name: nil)
              region.type = site.callee.return_variable.type
              following = terminal.after
              following = following.after while following.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              following.insert_before(region)
              site.region = region
            end
          end
        end
      end
    end
  end
end

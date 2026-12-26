# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Records which chains give back their part of the stack when they end. The size of a string and of the
          # objects that a call or a loop receives is known only when the program runs, so they are on the stack above
          # the frame.
          class StackPositions
            JUMPS = [Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::BreakNode,
                     Compiler::ASTIR::BareRubyAST::NextNode].freeze
            FRAMES = [Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
                      Compiler::ASTIR::BareRubyAST::LambdaNode].freeze

            # The nodes are the calls, the literals, and the loops that take a region.
            def initialize(root, nodes)
              @root = root
              @nodes = nodes
            end

            def restore
              sized = @nodes.flat_map { |node| sized_regions(node).map { [node, it] } }
              exceptional, ordinary = sized.partition { |_, region| exception_region?(region) }
              keep_exception_regions(exceptional)
              restore_stack(ordinary)
              nil
            end

            private

            def exception_region?(region) = region.is_a?(Compiler::ASTIR::BareRubyAST::ExceptionRegionNode)

            # A loop that packs an exception region also gives back the rest of what the run put there.
            def keep_exception_regions(sized)
              loops = packing_loops.select { |node| regions_outside(node).any? { exception_region?(it) } }
              (crossed_chains(sized) + packed_chains(loops)).each { it.keeps_exception_region = true }
            end

            # A chain gives back nothing when a chain around it still needs a part of what it put on the stack.
            def restore_stack(sized)
              ends = sized.flat_map { |_, region| [chain_of(region), *handling_chains(region)] }
              restoring = ends - crossed_chains(sized) - packed_chains(packing_loops)
              restoring.each { it.restores_stack_position = true unless ends_frame?(it) }
            end

            def crossed_chains(sized)
              sized.flat_map { |node, region| frame_chains(node).take_while { !it.equal?(chain_of(region)) } }
            end

            # An exception skips the ends of the chains that it leaves, so the chain that hands it to its own begin
            # gives back what they put on the stack.
            def handling_chains(region)
              return [] if ends_frame?(chain_of(region))

              frame_chains(region).drop(1).select { handles_exceptions?(it) }
            end

            def handles_exceptions?(terminal)
              owner = terminal.parent
              case [owner, terminal.sub_code_block_name]
              in [Compiler::ASTIR::BareRubyAST::BeginNode, :statements] then rescues?(owner) || cancels?(owner)
              in [Compiler::ASTIR::BareRubyAST::BeginNode, :else_clause] then cancels?(owner)
              in [Compiler::ASTIR::BareRubyAST::RescueNode, :statements]
                cancels?(owner.parent, owner.ensure_clauses)
              else false
              end
            end

            def rescues?(begin_node) = nodes_in(begin_node.rescue_clauses).any?(&:exception_class)

            # An ensure clause that jumps out of its begin ends the exception. A rescue clause has its own copies of it.
            def cancels?(begin_node, ensures = begin_node.ensure_clause)
              nodes_under(ensures).any? { JUMPS.include?(it.class) && !inside?(it.target, begin_node) }
            end

            def nodes_under(terminal)
              nodes_in(terminal).flat_map { [it, *it.sub_code_blocks.values.flat_map { |inner| nodes_under(inner) }] }
            end

            def sized_regions(node)
              regions =
                case node
                when Compiler::ASTIR::BareRubyAST::InterpolatedStringNode then [node.region]
                when Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
                     Compiler::ASTIR::BareRubyAST::EnvironmentNode
                  []
                else [node.received_region, *string_arguments(node)]
                end
              regions.compact
            end

            def string_arguments(node)
              return [] unless node.sub_code_blocks.key?(:region_arguments)

              nodes_in(node.region_arguments).map(&:region).select { it.type == :String }
            end

            def packing_loops = @nodes.select { it.sub_code_blocks.key?(:moved_regions) }

            # A loop that packs the objects of a run also gives back the rest of what the run put on the stack.
            def packed_chains(loops)
              loops.flat_map { |node| [node.statements, *regions_inside(node).map { chain_of(it) }] }
            end

            def regions_inside(loop_node) = moved_regions(loop_node).select { inside?(it, loop_node) }

            def regions_outside(loop_node) = moved_regions(loop_node).reject { inside?(it, loop_node) }

            def moved_regions(loop_node) = nodes_in(loop_node.moved_regions).map(&:region)

            def inside?(node, ancestor)
              node = node.parent until node.nil? || node.equal?(ancestor)
              !node.nil?
            end

            def nodes_in(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def chain_of(node) = node.parent.sub_code_blocks.fetch(node.sub_code_block_name)

            # A method, a block, or a lambda does not run in the chains around it.
            def frame_chains(node)
              chains = [chain_of(node)]
              until ends_frame?(chains.last)
                node = node.parent
                chains << chain_of(node)
              end
              chains
            end

            # The end of a function and the end of the program give back the stack without a record.
            def ends_frame?(terminal)
              owner = terminal.parent
              owner.equal?(@root) || frame?(owner) || frame?(owner.parent)
            end

            def frame?(node) = FRAMES.include?(node.class)
          end
        end
      end
    end
  end
end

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
            # The nodes are the calls, the literals, and the loops that take a region.
            def initialize(root, nodes)
              @root = root
              @nodes = nodes
            end

            # A chain gives back nothing when a chain around it still needs a part of what it put on the stack.
            def restore
              ends = @nodes.flat_map { |node| sized_regions(node).map { [node, chain_of(it)] } }
              restoring = ends.map(&:last) - ends.flat_map { outlived_chains(*it) } - packed_chains
              restoring.each { it.restores_stack_position = true unless ends_frame?(it) }
              nil
            end

            private

            def outlived_chains(node, chain) = frame_chains(node).take_while { !it.equal?(chain) }

            def sized_regions(node)
              regions =
                case node
                when Compiler::ASTIR::BareRubyAST::InterpolatedStringNode then [node.region]
                when Compiler::ASTIR::BareRubyAST::ArrayNode, Compiler::ASTIR::BareRubyAST::RangeNode,
                     Compiler::ASTIR::BareRubyAST::EnvironmentNode
                  []
                else [node.received_region, *string_arguments(node)]
                end
              regions.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
            end

            def string_arguments(node)
              return [] unless node.sub_code_blocks.key?(:region_arguments)

              nodes_in(node.region_arguments).map(&:region).select { it.type == :String }
            end

            # A loop that packs the objects of a run also gives back the rest of what the run put on the stack.
            def packed_chains
              loops = @nodes.select { |node| node.sub_code_blocks.key?(:moved_regions) }
              loops.flat_map do |node|
                moved = nodes_in(node.moved_regions).map(&:region).select { inside?(it, node) }
                [node.statements, *moved.map { chain_of(it) }]
              end
            end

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

            def frame?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
                   Compiler::ASTIR::BareRubyAST::LambdaNode
                true
              else false
              end
            end
          end
        end
      end
    end
  end
end

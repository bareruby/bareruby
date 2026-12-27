# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # ObjectMoves tells which calls choose one of several regions for the objects that they create.
          class ObjectMoves
            def initialize(root)
              @root = root
            end

            def any? = descendants(@root).any? { candidates(it).any? }

            # The regions of one candidate are passed together, one for each parameter that has a choice.
            def candidates(call)
              arguments = call.sub_code_blocks[:region_arguments]
              return [] if arguments.nil? || call.is_a?(Compiler::ASTIR::BareRubyAST::YieldNode)

              regions = chain(arguments).group_by(&:parameter).values.select { it.size > 1 }
              regions.map { |choices| choices.map(&:region) }.transpose
            end

            private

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

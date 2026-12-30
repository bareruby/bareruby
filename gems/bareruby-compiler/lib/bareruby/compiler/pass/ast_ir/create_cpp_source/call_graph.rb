# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # CallGraph tells what each node calls and which functions run a node. A function is a method, a block or a
          # lambda.
          class CallGraph
            attr_reader :nodes

            def initialize(root)
              @nodes = descendants(root)
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees.to_a : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *paths&.filter_map(&:callee)]
            end

            # The functions with one of the nodes, and the functions that call them.
            def with_callers(nodes)
              waiting = nodes.map { it.frame? ? it : frame(it) }
              found = {}.compare_by_identity
              until waiting.empty?
                function = waiting.pop
                next if function.nil? || found.key?(function)

                found[function] = true
                waiting.concat(callers.fetch(function, []))
              end
              found
            end

            # The function around the node.
            def frame(node) = node.each_ancestor.find(&:frame?)

            def nodes_in_frame(node)
              node.sub_code_blocks.each_value.flat_map(&:to_a).flat_map { it.frame? ? [] : [it, *nodes_in_frame(it)] }
            end

            private

            def callers
              return @callers if @callers

              @callers = {}.compare_by_identity
              @nodes.each { |node| callees(node).each { (@callers[it] ||= []) << frame(node) } }
              @callers
            end

            def descendants(node)
              children = node.sub_code_blocks.each_value.flat_map(&:to_a)
              [*children, *children.flat_map { descendants(it) }]
            end
          end
        end
      end
    end
  end
end

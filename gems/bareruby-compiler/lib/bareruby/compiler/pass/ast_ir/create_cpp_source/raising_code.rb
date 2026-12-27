# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # RaisingCode tells which parts of the program an exception can leave.
          class RaisingCode
            FRAMES = [
              Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
              Compiler::ASTIR::BareRubyAST::LambdaNode
            ].freeze

            def initialize(root, reachable_code)
              @reachable_code = reachable_code
              @failures = chain(root.failures).reject { it.body.after.body.before.failure_class }
              @definitions = {}.compare_by_identity
              find_definitions(root)
            end

            # An exception that a rescue clause inside the node takes counts too.
            def raises?(node) = raising?(node) || nodes_in_frame(node).any? { raising?(it) }

            def calls_raising?(node) = callees(node).any? { @definitions.key?(it) }

            private

            def find_definitions(root)
              natives, written = descendants(root).select { frame?(it) }.partition { native?(it) }
              [*natives.select { chain(it.raises).any? }, *@failures].each { @definitions[it] = true }
              find_raising(written.map { [it, nodes_in_frame(it)] })
            end

            # A definition whose code calls a definition that raises raises too.
            def find_raising(definitions)
              raising, others = definitions.partition { |_, nodes| nodes.any? { raising?(it) } }
              raising.map(&:first).each { @definitions[it] = true }
              find_raising(others) if raising.any?
            end

            def native?(node)
              node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) && node.kind == :native_def
            end

            def frame?(node) = FRAMES.any? { node.is_a?(it) }

            def raising?(node)
              return false unless @reachable_code.visited?(node)
              return true if node.is_a?(Compiler::ASTIR::BareRubyAST::RaiseExceptionNode)

              calls_raising?(node) || failures_of(node).any? { @failures.include?(it.callee) }
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *(chain(paths).filter_map(&:callee) if paths)]
            end

            def failures_of(node) = (terminal = node.sub_code_blocks[:failures]) ? chain(terminal) : []

            def nodes_in_frame(node)
              children(node).flat_map { frame?(it) ? [] : [it, *nodes_in_frame(it)] }
            end

            def descendants(node) = children(node).flat_map { [it, *descendants(it)] }

            def children(node) = node.sub_code_blocks.each_value.flat_map { chain(it) }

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

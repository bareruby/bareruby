# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          # RaisingNodes finds a node that lets an exception of one class out of the statements around it. InferTypes
          # found all of them, but it left only the first one in the tree as the source of a way.
          class RaisingNodes
            CALLEES = %i[callee nil_callee].freeze

            def initialize(exception_class)
              @exception_class = exception_class
              @searched = {}
            end

            def find(statements)
              nodes_in_frame(statements).find { raises?(it, statements.parent, nil, false) }
            end

            private

            # The owner is the begin, the rescue clause, the method, the block or the lambda that the exception leaves.
            def raises?(node, owner, block, handling)
              path = path_from(owner, node)
              handled = path.filter_map { handled_class(it) }
              return false if rescued?(path, owner) || ends_program?(handled)

              handling ||= handled.any?
              raises_here?(node, handling) ||
                called_codes(node, block).any? { |code, passed| code_raises?(code, passed, handling) }
            end

            # The program ends at a new exception while it handles another one, so then only the handled one can leave.
            def ends_program?(handled) = handled.any? && !handled.intersect?([@exception_class, :current])

            def path_from(owner, node) = [node, *node.each_ancestor.take_while { !it.equal?(owner) }]

            def handled_class(node)
              case (clause = node.parent)
              when AST::RescueNode then clause.exception_class unless node.sub_code_block_name == :exceptions
              when AST::EnsureNode then clause.exception_class
              end
            end

            # InferTypes already knew that the rescue clauses of the owner do not take the exception.
            def rescued?(path, owner)
              path.any? do |node|
                node.parent.is_a?(AST::BeginNode) && !node.parent.equal?(owner) &&
                  node.sub_code_block_name == :statements &&
                  node.parent.rescue_clauses.any? { it.exception_class == @exception_class }
              end
            end

            def raises_here?(node, handling)
              return false unless node.is_a?(AST::RaiseExceptionNode)
              return !handling && node.exception_class == @exception_class if node.exception_class

              argument = node.arguments.after
              argument.terminal? || holds?(argument.value.before)
            end

            def holds?(value) = value.type.nil? || AST::TypeName.non_nil(value.type) == @exception_class

            # Each code comes with the block that its yields run, or nil when they can run any of their callees. The
            # callees name at least one copy of each literal, and all copies raise the same exceptions.
            def called_codes(node, block)
              return [[block, nil]] if block && node.is_a?(AST::YieldNode)
              return [*node.callees, *callees(node)].map { [it, nil] } if node.block_call?

              written = node.sub_code_blocks[:block]&.after
              callees(node).map { [it, (written if written.is_a?(AST::BlockNode))] }
            end

            def callees(node)
              nodes = [node, *node.sub_code_blocks[:nil_argument_paths], *node.sub_code_blocks[:failures]]
              nodes.flat_map { |called| CALLEES.filter_map { called.public_send(it) if called.respond_to?(it) } }
            end

            def code_raises?(code, block, handling)
              return false if @searched.key?([code, block, handling])

              @searched[[code, block, handling]] = true
              return native_raises?(code) if native?(code)

              nodes_in_frame(code).any? { raises?(it, code, block, handling) }
            end

            def native?(code) = code.is_a?(AST::MethodDefinitionNode) && code.kind == :native_def

            def native_raises?(code)
              code.raises.any? { AST::TypeName.class_of_singleton(it.type) == @exception_class }
            end

            def nodes_in_frame(node)
              children = node.terminal? ? node.to_a : node.sub_code_blocks.each_value.flat_map(&:to_a)
              children.flat_map { it.frame? ? [] : [it, *nodes_in_frame(it)] }
            end
          end
        end
      end
    end
  end
end

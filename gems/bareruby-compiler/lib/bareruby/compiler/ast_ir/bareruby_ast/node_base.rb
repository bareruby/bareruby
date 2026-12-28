# frozen_string_literal: true

require_relative "node_fields"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NodeBase
          extend NodeFields::ClassMethods

          attr_reader :span, :parent, :sub_code_block_name, :before, :after, :sub_code_blocks

          def initialize(span:)
            @span = span
            @parent = nil
            @sub_code_block_name = nil
            @before = nil
            @after = nil
            @sub_code_blocks = {}
          end

          def terminal? = false
          def loop? = false
          def class_definition? = false
          def frame? = false
          def block_literal? = false
          def block_call? = false

          def each_descendant(&)
            return to_enum(:each_descendant) unless block_given?

            sub_code_blocks.each_value { it.each_descendant(&) }
            self
          end

          def each_ancestor(&)
            return to_enum(:each_ancestor) unless block_given?

            node = self
            yield node while (node = node.parent)
            self
          end

          def inside?(ancestor) = equal?(ancestor) || each_ancestor.any? { it.equal?(ancestor) }

          # A default value of a parameter is outside the body of the method, but self is the self of the body there.
          def enclosing_self_variable
            scope = parent
            until scope.is_a?(ScopeNode) && scope.self_variable
              scope = scope.parent
              scope = scope.body_scope if scope.is_a?(MethodDefinitionNode)
            end
            scope.self_variable
          end

          def replace(replacement)
            insert_before(replacement)
            detach
          end

          def insert_before(new_node)
            new_node.parent = parent
            new_node.sub_code_block_name = sub_code_block_name
            new_node.before = before
            new_node.after = self
            before.after = new_node
            @before = new_node
          end

          def insert_after(new_node)
            new_node.parent = parent
            new_node.sub_code_block_name = sub_code_block_name
            new_node.before = self
            new_node.after = after
            after.before = new_node
            @after = new_node
          end

          def detach
            before.after = after
            after.before = before
            @parent = nil
            @sub_code_block_name = nil
            @before = nil
            @after = nil
            self
          end

          def delete
            detach
            nil
          end

          def duplicate
            copies = {}.compare_by_identity
            copy = duplicate_into(copies)
            copies.each_value { it.redirect_references(copies) }
            copy
          end

          def redirect_references(_copies) = nil

          protected

          attr_writer :parent, :sub_code_block_name, :before, :after

          def duplicate_into(copies)
            copy = dup
            copies[self] = copy
            sub_code_blocks.each do |name, terminal_node|
              child = terminal_node.after
              until child.terminal?
                copy.sub_code_blocks[name].insert_before(child.duplicate_into(copies))
                child = child.after
              end
            end
            copy
          end

          private

          # A plain dup would share the terminal nodes, so inserting into the copy would rewrite the original chains.
          def initialize_copy(source)
            super
            @parent = nil
            @sub_code_block_name = nil
            @before = nil
            @after = nil
            @sub_code_blocks = source.sub_code_blocks.transform_values(&:dup)
            @sub_code_blocks.each_value { it.parent = self }
          end
        end
      end
    end
  end
end

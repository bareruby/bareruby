# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NodeBase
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

          protected

          attr_writer :parent, :sub_code_block_name, :before, :after
        end
      end
    end
  end
end

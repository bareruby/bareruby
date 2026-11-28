# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class UnlessNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              predicate: SubCodeBlockTerminalNode.new(self, :predicate),
              statements: SubCodeBlockTerminalNode.new(self, :statements),
              else_clause: SubCodeBlockTerminalNode.new(self, :else_clause)
            }
          end

          def predicate = @sub_code_blocks[:predicate]
          def statements = @sub_code_blocks[:statements]
          def else_clause = @sub_code_blocks[:else_clause]

          def deconstruct_keys(_keys) = { span:, predicate:, statements:, else_clause: }
        end
      end
    end
  end
end

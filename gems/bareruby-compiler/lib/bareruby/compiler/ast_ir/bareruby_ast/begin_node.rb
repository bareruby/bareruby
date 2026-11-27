# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BeginNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              statements: SubCodeBlockTerminalNode.new(self, :statements),
              rescue_clauses: SubCodeBlockTerminalNode.new(self, :rescue_clauses),
              else_clause: SubCodeBlockTerminalNode.new(self, :else_clause),
              ensure_clause: SubCodeBlockTerminalNode.new(self, :ensure_clause)
            }
          end

          def statements = @sub_code_blocks[:statements]
          def rescue_clauses = @sub_code_blocks[:rescue_clauses]
          def else_clause = @sub_code_blocks[:else_clause]
          def ensure_clause = @sub_code_blocks[:ensure_clause]

          def deconstruct_keys(_keys) = { span:, statements:, rescue_clauses:, else_clause:, ensure_clause: }
        end
      end
    end
  end
end

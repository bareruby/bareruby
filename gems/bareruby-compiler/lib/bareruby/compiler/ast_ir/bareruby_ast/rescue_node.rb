# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RescueNode < NodeBase
          attr_reader :variable
          attr_accessor :exception_class

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @exception_class = nil
            @sub_code_blocks = {
              exceptions: SubCodeBlockTerminalNode.new(self, :exceptions),
              variables: SubCodeBlockTerminalNode.new(self, :variables),
              statements: SubCodeBlockTerminalNode.new(self, :statements),
              ensure_clauses: SubCodeBlockTerminalNode.new(self, :ensure_clauses)
            }
          end

          def exceptions = @sub_code_blocks[:exceptions]
          def variables = @sub_code_blocks[:variables]
          def statements = @sub_code_blocks[:statements]

          def ensure_clauses = @sub_code_blocks[:ensure_clauses]

          def deconstruct_keys(_keys)
            { span:, exceptions:, variables:, variable:, exception_class:, statements:, ensure_clauses: }
          end

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            nil
          end
        end
      end
    end
  end
end

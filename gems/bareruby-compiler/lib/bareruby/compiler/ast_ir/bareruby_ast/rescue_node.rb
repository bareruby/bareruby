# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RescueNode < NodeBase
          attr_reader :variable

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @sub_code_blocks = {
              exceptions: SubCodeBlockTerminalNode.new(self, :exceptions),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def exceptions = @sub_code_blocks[:exceptions]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, exceptions:, variable:, statements: }

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            nil
          end
        end
      end
    end
  end
end

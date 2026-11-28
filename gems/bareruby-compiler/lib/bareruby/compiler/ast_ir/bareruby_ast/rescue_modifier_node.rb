# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RescueModifierNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              expression: SubCodeBlockTerminalNode.new(self, :expression),
              rescue_expression: SubCodeBlockTerminalNode.new(self, :rescue_expression)
            }
          end

          def expression = @sub_code_blocks[:expression]
          def rescue_expression = @sub_code_blocks[:rescue_expression]

          def deconstruct_keys(_keys) = { span:, expression:, rescue_expression: }
        end
      end
    end
  end
end

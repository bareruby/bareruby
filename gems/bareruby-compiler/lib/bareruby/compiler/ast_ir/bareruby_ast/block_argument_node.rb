# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BlockArgumentNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = { expression: SubCodeBlockTerminalNode.new(self, :expression) }
          end

          def expression = @sub_code_blocks[:expression]

          def deconstruct_keys(_keys) = { span:, expression: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ReturnNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = { value: SubCodeBlockTerminalNode.new(self, :value) }
          end

          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, value: }
        end
      end
    end
  end
end

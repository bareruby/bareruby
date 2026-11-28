# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ForwardingSuperNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = { block: SubCodeBlockTerminalNode.new(self, :block) }
          end

          def block = @sub_code_blocks[:block]

          def deconstruct_keys(_keys) = { span:, block: }
        end
      end
    end
  end
end

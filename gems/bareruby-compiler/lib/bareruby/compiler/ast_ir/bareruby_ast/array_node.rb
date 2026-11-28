# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ArrayNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = { elements: SubCodeBlockTerminalNode.new(self, :elements) }
          end

          def elements = @sub_code_blocks[:elements]

          def deconstruct_keys(_keys) = { span:, elements: }
        end
      end
    end
  end
end

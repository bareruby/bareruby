# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class AndWriteNode < NodeBase
          attr_accessor :type

          def initialize(span:)
            super
            @type = nil
            @sub_code_blocks = {
              target: SubCodeBlockTerminalNode.new(self, :target),
              value: SubCodeBlockTerminalNode.new(self, :value)
            }
          end

          def target = @sub_code_blocks[:target]
          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, target:, value:, type: }
        end
      end
    end
  end
end

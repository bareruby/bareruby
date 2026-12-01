# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class OperatorWriteNode < NodeBase
          attr_reader :binary_operator
          attr_accessor :callee

          def initialize(span:, binary_operator:)
            super(span:)
            @binary_operator = binary_operator
            @callee = nil
            @sub_code_blocks = {
              target: SubCodeBlockTerminalNode.new(self, :target),
              value: SubCodeBlockTerminalNode.new(self, :value)
            }
          end

          def target = @sub_code_blocks[:target]
          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, target:, binary_operator:, callee:, value: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            nil
          end
        end
      end
    end
  end
end

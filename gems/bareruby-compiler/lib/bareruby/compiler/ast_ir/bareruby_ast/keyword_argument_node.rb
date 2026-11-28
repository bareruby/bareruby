# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class KeywordArgumentNode < NodeBase
          attr_reader :name

          def initialize(span:, name:)
            super(span:)
            @name = name
            @sub_code_blocks = { value: SubCodeBlockTerminalNode.new(self, :value) }
          end

          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, name:, value: }
        end
      end
    end
  end
end

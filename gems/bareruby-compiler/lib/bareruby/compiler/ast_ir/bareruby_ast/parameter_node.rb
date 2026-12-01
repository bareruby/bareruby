# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ParameterNode < NodeBase
          attr_reader :variable

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @sub_code_blocks = { value: SubCodeBlockTerminalNode.new(self, :value) }
          end

          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, variable:, value: }

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            nil
          end
        end
      end
    end
  end
end

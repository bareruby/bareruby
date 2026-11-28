# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BlockNode < NodeBase
          attr_reader :trailing_comma

          def initialize(span:, trailing_comma:)
            super(span:)
            @trailing_comma = trailing_comma
            @sub_code_blocks = {
              positional_parameters: SubCodeBlockTerminalNode.new(self, :positional_parameters),
              keyword_parameters: SubCodeBlockTerminalNode.new(self, :keyword_parameters),
              block_parameter: SubCodeBlockTerminalNode.new(self, :block_parameter),
              block_locals: SubCodeBlockTerminalNode.new(self, :block_locals),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def positional_parameters = @sub_code_blocks[:positional_parameters]
          def keyword_parameters = @sub_code_blocks[:keyword_parameters]
          def block_parameter = @sub_code_blocks[:block_parameter]
          def block_locals = @sub_code_blocks[:block_locals]
          def body = @sub_code_blocks[:body]

          def deconstruct_keys(_keys)
            {
              span:, positional_parameters:, keyword_parameters:, block_parameter:, block_locals:,
              body:, trailing_comma:
            }
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class DefNode < NodeBase
          attr_reader :name, :forwarding

          def initialize(span:, name:, forwarding:)
            super(span:)
            @name = name
            @forwarding = forwarding
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              positional_parameters: SubCodeBlockTerminalNode.new(self, :positional_parameters),
              keyword_parameters: SubCodeBlockTerminalNode.new(self, :keyword_parameters),
              block_parameter: SubCodeBlockTerminalNode.new(self, :block_parameter),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def positional_parameters = @sub_code_blocks[:positional_parameters]
          def keyword_parameters = @sub_code_blocks[:keyword_parameters]
          def block_parameter = @sub_code_blocks[:block_parameter]
          def body = @sub_code_blocks[:body]

          def deconstruct_keys(_keys)
            {
              span:, receiver:, name:, positional_parameters:, keyword_parameters:, block_parameter:, body:, forwarding:
            }
          end
        end
      end
    end
  end
end

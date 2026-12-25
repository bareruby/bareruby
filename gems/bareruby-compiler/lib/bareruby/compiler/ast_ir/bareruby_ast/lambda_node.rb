# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class LambdaNode < NodeBase
          attr_reader :return_variable
          attr_accessor :environment

          def initialize(span:, return_variable:)
            super(span:)
            @return_variable = return_variable
            @environment = nil
            @sub_code_blocks = {
              positional_parameters: SubCodeBlockTerminalNode.new(self, :positional_parameters),
              keyword_parameters: SubCodeBlockTerminalNode.new(self, :keyword_parameters),
              block_parameter: SubCodeBlockTerminalNode.new(self, :block_parameter),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def positional_parameters = @sub_code_blocks[:positional_parameters]
          def keyword_parameters = @sub_code_blocks[:keyword_parameters]
          def block_parameter = @sub_code_blocks[:block_parameter]
          def body = @sub_code_blocks[:body]

          def deconstruct_keys(_keys)
            {
              span:, positional_parameters:, keyword_parameters:, block_parameter:, body:, return_variable:,
              environment:
            }
          end

          def redirect_references(copies)
            @return_variable = copies.fetch(@return_variable, @return_variable)
            @environment = copies.fetch(@environment, @environment)
            nil
          end
        end
      end
    end
  end
end

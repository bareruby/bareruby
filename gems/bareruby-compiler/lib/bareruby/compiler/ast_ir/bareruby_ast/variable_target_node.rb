# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class VariableTargetNode < NodeBase
          attr_reader :name, :qualified
          attr_accessor :variable, :type, :owners

          def initialize(span:, name:, qualified:, variable:)
            super(span:)
            @name = name
            @qualified = qualified
            @variable = variable
            @type = nil
            @owners = nil
            @sub_code_blocks = { receiver: SubCodeBlockTerminalNode.new(self, :receiver) }
          end

          def receiver = @sub_code_blocks[:receiver]

          def deconstruct_keys(_keys) = { span:, receiver:, name:, qualified:, variable:, type:, owners: }

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            nil
          end
        end
      end
    end
  end
end

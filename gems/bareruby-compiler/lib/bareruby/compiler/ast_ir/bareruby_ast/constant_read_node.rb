# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ConstantReadNode < NodeBase
          attr_reader :name, :qualified
          attr_accessor :type, :owners

          def initialize(span:, name:, qualified:)
            super(span:)
            @name = name
            @qualified = qualified
            @type = nil
            @owners = nil
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys) = { span:, receiver:, failures:, name:, qualified:, type:, owners: }
        end
      end
    end
  end
end

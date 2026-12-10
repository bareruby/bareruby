# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class PrimitiveCallNode < NodeBase
          attr_reader :name, :forwarding

          def initialize(span:, name:, forwarding:)
            super(span:)
            @name = name
            @forwarding = forwarding
            @sub_code_blocks = { arguments: SubCodeBlockTerminalNode.new(self, :arguments) }
          end

          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, name:, arguments:, forwarding: }
        end
      end
    end
  end
end

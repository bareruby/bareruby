# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class PrimitiveCallNode < NodeBase
          attr_reader :name, :forwarding
          attr_accessor :callee

          def initialize(span:, name:, forwarding:)
            super(span:)
            @name = name
            @forwarding = forwarding
            @callee = nil
            @sub_code_blocks = { arguments: SubCodeBlockTerminalNode.new(self, :arguments) }
          end

          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, name:, arguments:, forwarding:, callee: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            nil
          end
        end
      end
    end
  end
end

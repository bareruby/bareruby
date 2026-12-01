# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SuperNode < NodeBase
          attr_reader :forwarding
          attr_accessor :callee

          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @callee = nil
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              block: SubCodeBlockTerminalNode.new(self, :block)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def block = @sub_code_blocks[:block]

          def deconstruct_keys(_keys) = { span:, arguments:, block:, forwarding:, callee: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            nil
          end
        end
      end
    end
  end
end

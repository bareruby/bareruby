# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SuperNode < NodeBase
          attr_reader :forwarding

          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              keyword_arguments: SubCodeBlockTerminalNode.new(self, :keyword_arguments),
              block: SubCodeBlockTerminalNode.new(self, :block)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def keyword_arguments = @sub_code_blocks[:keyword_arguments]
          def block = @sub_code_blocks[:block]

          def deconstruct_keys(_keys) = { span:, arguments:, keyword_arguments:, block:, forwarding: }
        end
      end
    end
  end
end

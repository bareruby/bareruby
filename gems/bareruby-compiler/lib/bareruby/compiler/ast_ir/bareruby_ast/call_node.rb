# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CallNode < NodeBase
          attr_reader :name, :safe_navigation, :forwarding

          def initialize(span:, name:, safe_navigation:, forwarding:)
            super(span:)
            @name = name
            @safe_navigation = safe_navigation
            @forwarding = forwarding
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              keyword_arguments: SubCodeBlockTerminalNode.new(self, :keyword_arguments),
              block: SubCodeBlockTerminalNode.new(self, :block)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def arguments = @sub_code_blocks[:arguments]
          def keyword_arguments = @sub_code_blocks[:keyword_arguments]
          def block = @sub_code_blocks[:block]

          def deconstruct_keys(_keys)
            { span:, receiver:, name:, arguments:, keyword_arguments:, block:, safe_navigation:, forwarding: }
          end
        end
      end
    end
  end
end

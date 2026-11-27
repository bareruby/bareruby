# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class StatementsNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = { body: SubCodeBlockTerminalNode.new(self, :body) }
          end

          def body = @sub_code_blocks[:body]

          def deconstruct_keys(_keys) = { span:, body: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ConstantPathTargetNode < NodeBase
          attr_reader :name, :lexical_scope

          def initialize(span:, name:, lexical_scope:)
            super(span:)
            @name = name
            @lexical_scope = lexical_scope
            @sub_code_blocks = { receiver: SubCodeBlockTerminalNode.new(self, :receiver) }
          end

          def receiver = @sub_code_blocks[:receiver]

          def deconstruct_keys(_keys) = { span:, receiver:, name:, lexical_scope: }
        end
      end
    end
  end
end

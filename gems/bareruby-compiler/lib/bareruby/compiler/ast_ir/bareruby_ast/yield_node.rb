# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class YieldNode < NodeBase
          attr_reader :block_parameter
          attr_accessor :callees

          def initialize(span:, block_parameter:)
            super(span:)
            @block_parameter = block_parameter
            @callees = nil
            @sub_code_blocks = { arguments: SubCodeBlockTerminalNode.new(self, :arguments) }
          end

          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, arguments:, block_parameter:, callees: }

          def redirect_references(copies)
            @block_parameter = copies.fetch(@block_parameter, @block_parameter)
            @callees = @callees&.map { copies.fetch(it, it) }
            nil
          end
        end
      end
    end
  end
end

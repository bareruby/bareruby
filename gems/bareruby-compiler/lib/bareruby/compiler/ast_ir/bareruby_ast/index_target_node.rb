# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class IndexTargetNode < NodeBase
          attr_accessor :reader_callee, :writer_callee

          def initialize(span:)
            super
            @reader_callee = nil
            @writer_callee = nil
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              arguments: SubCodeBlockTerminalNode.new(self, :arguments)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, receiver:, arguments:, reader_callee:, writer_callee: }

          def redirect_references(copies)
            @reader_callee = copies.fetch(@reader_callee, @reader_callee)
            @writer_callee = copies.fetch(@writer_callee, @writer_callee)
            nil
          end
        end
      end
    end
  end
end

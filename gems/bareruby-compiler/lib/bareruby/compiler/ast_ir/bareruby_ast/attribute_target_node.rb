# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class AttributeTargetNode < NodeBase
          attr_reader :name, :safe_navigation
          attr_accessor :reader_callee, :writer_callee

          def initialize(span:, name:, safe_navigation:)
            super(span:)
            @name = name
            @safe_navigation = safe_navigation
            @reader_callee = nil
            @writer_callee = nil
            @sub_code_blocks = { receiver: SubCodeBlockTerminalNode.new(self, :receiver) }
          end

          def receiver = @sub_code_blocks[:receiver]

          def deconstruct_keys(_keys) = { span:, receiver:, name:, safe_navigation:, reader_callee:, writer_callee: }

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

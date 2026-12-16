# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RaiseExceptionNode < NodeBase
          attr_reader :forwarding
          attr_accessor :exception_class, :callee

          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @exception_class = nil
            @callee = nil
            @sub_code_blocks = { arguments: SubCodeBlockTerminalNode.new(self, :arguments) }
          end

          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, arguments:, forwarding:, exception_class:, callee: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            nil
          end
        end
      end
    end
  end
end

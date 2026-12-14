# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ProcCallNode < NodeBase
          attr_reader :forwarding
          attr_accessor :callees

          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @callees = nil
            @sub_code_blocks = { arguments: SubCodeBlockTerminalNode.new(self, :arguments) }
          end

          def arguments = @sub_code_blocks[:arguments]

          def deconstruct_keys(_keys) = { span:, arguments:, forwarding:, callees: }

          def redirect_references(copies)
            @callees = @callees&.map { copies.fetch(it, it) }
            nil
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class PrimitiveCallNode < NodeBase
          attr_reader :name
          attr_accessor :records_holder

          def initialize(span:, name:)
            super(span:)
            @name = name
            @records_holder = nil
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys) = { span:, name:, arguments:, failures:, records_holder: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ReturnNode < NodeBase
          attr_accessor :target, :running_variable

          def initialize(span:, target:)
            super(span:)
            @target = target
            @running_variable = nil
            @sub_code_blocks = {
              value: SubCodeBlockTerminalNode.new(self, :value),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def value = @sub_code_blocks[:value]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys) = { span:, target:, running_variable:, value:, failures: }

          def redirect_references(copies)
            @target = copies.fetch(@target, @target)
            nil
          end
        end
      end
    end
  end
end

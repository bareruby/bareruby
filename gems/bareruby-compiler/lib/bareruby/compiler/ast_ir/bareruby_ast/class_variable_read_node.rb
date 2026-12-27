# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassVariableReadNode < NodeBase
          attr_reader :name
          attr_accessor :type, :owners

          def initialize(span:, name:)
            super(span:)
            @name = name
            @type = nil
            @owners = nil
            @sub_code_blocks = { failures: SubCodeBlockTerminalNode.new(self, :failures) }
          end

          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys) = { span:, failures:, name:, type:, owners: }
        end
      end
    end
  end
end

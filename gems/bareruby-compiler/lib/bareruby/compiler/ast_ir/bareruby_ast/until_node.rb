# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class UntilNode < NodeBase
          attr_reader :begin_modifier
          attr_accessor :type

          def initialize(span:, begin_modifier:)
            super(span:)
            @begin_modifier = begin_modifier
            @type = nil
            @sub_code_blocks = {
              predicate: SubCodeBlockTerminalNode.new(self, :predicate),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def predicate = @sub_code_blocks[:predicate]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, predicate:, statements:, begin_modifier:, type: }
        end
      end
    end
  end
end

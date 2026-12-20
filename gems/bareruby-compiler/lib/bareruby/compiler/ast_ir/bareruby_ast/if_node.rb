# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class IfNode < NodeBase
          attr_accessor :type

          def initialize(span:)
            super
            @type = nil
            @sub_code_blocks = {
              predicate: SubCodeBlockTerminalNode.new(self, :predicate),
              statements: SubCodeBlockTerminalNode.new(self, :statements),
              subsequent: SubCodeBlockTerminalNode.new(self, :subsequent)
            }
          end

          def predicate = @sub_code_blocks[:predicate]
          def statements = @sub_code_blocks[:statements]
          def subsequent = @sub_code_blocks[:subsequent]

          def deconstruct_keys(_keys) = { span:, predicate:, statements:, subsequent:, type: }
        end
      end
    end
  end
end

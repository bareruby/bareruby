# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class WhenNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              conditions: SubCodeBlockTerminalNode.new(self, :conditions),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def conditions = @sub_code_blocks[:conditions]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, conditions:, statements: }
        end
      end
    end
  end
end

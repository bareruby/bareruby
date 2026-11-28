# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ForNode < NodeBase
          attr_reader :name, :depth

          def initialize(span:, name:, depth:)
            super(span:)
            @name = name
            @depth = depth
            @sub_code_blocks = {
              collection: SubCodeBlockTerminalNode.new(self, :collection),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def collection = @sub_code_blocks[:collection]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, name:, depth:, collection:, statements: }
        end
      end
    end
  end
end

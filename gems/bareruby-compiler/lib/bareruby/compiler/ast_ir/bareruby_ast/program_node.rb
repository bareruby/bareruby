# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ProgramNode < NodeBase
          attr_reader :path

          def initialize(span:, path:)
            super(span:)
            @path = path
            @sub_code_blocks = { statements: SubCodeBlockTerminalNode.new(self, :statements) }
          end

          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, path:, statements: }
        end
      end
    end
  end
end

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
            @sub_code_blocks = { scope: SubCodeBlockTerminalNode.new(self, :scope) }
          end

          def scope = @sub_code_blocks[:scope]

          def deconstruct_keys(_keys) = { span:, path:, scope: }
        end
      end
    end
  end
end

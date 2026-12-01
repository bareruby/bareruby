# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ForNode < NodeBase
          attr_reader :variable
          attr_accessor :each_callee

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @each_callee = nil
            @sub_code_blocks = {
              collection: SubCodeBlockTerminalNode.new(self, :collection),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def collection = @sub_code_blocks[:collection]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys) = { span:, variable:, each_callee:, collection:, statements: }

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            @each_callee = copies.fetch(@each_callee, @each_callee)
            nil
          end
        end
      end
    end
  end
end

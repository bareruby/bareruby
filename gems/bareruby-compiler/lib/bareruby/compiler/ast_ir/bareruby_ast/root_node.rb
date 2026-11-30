# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RootNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              programs: SubCodeBlockTerminalNode.new(self, :programs),
              definitions: SubCodeBlockTerminalNode.new(self, :definitions),
              global_variables: SubCodeBlockTerminalNode.new(self, :global_variables)
            }
          end

          def programs = @sub_code_blocks[:programs]
          def definitions = @sub_code_blocks[:definitions]
          def global_variables = @sub_code_blocks[:global_variables]

          def deconstruct_keys(_keys) = { span:, programs:, definitions:, global_variables: }
        end
      end
    end
  end
end

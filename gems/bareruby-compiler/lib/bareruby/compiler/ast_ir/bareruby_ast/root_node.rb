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
            @sub_code_blocks = { programs: SubCodeBlockTerminalNode.new(self, :programs) }
          end

          def programs = @sub_code_blocks[:programs]

          def deconstruct_keys(_keys) = { span:, programs: }
        end
      end
    end
  end
end

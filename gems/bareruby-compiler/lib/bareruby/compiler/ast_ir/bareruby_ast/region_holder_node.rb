# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RegionHolderNode < NodeBase
          attr_reader :path

          def initialize(span:, path:)
            super(span:)
            @path = path
            @sub_code_blocks = { base: SubCodeBlockTerminalNode.new(self, :base) }
          end

          def base = @sub_code_blocks[:base]

          def deconstruct_keys(_keys) = { span:, base:, path: }
        end
      end
    end
  end
end

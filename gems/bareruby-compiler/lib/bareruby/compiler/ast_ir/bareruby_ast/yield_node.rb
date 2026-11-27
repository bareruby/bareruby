# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class YieldNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              keyword_arguments: SubCodeBlockTerminalNode.new(self, :keyword_arguments)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def keyword_arguments = @sub_code_blocks[:keyword_arguments]

          def deconstruct_keys(_keys) = { span:, arguments:, keyword_arguments: }
        end
      end
    end
  end
end

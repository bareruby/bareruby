# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class InterpolatedStringNode < NodeBase
          attr_accessor :region

          def initialize(span:)
            super
            @region = nil
            @sub_code_blocks = { parts: SubCodeBlockTerminalNode.new(self, :parts) }
          end

          def parts = @sub_code_blocks[:parts]

          def deconstruct_keys(_keys) = { span:, parts:, region: }

          def redirect_references(copies)
            @region = copies.fetch(@region, @region)
            nil
          end
        end
      end
    end
  end
end

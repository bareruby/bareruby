# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NodeBase
          attr_reader :span, :parent, :sub_code_block_name, :before, :after, :sub_code_blocks

          def initialize(span:)
            @span = span
            @parent = nil
            @sub_code_block_name = nil
            @before = nil
            @after = nil
            @sub_code_blocks = {}
          end
        end
      end
    end
  end
end

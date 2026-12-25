# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ForNode < NodeBase
          attr_reader :variable
          attr_accessor :each_callee, :received_region

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @each_callee = nil
            @received_region = nil
            @sub_code_blocks = {
              moved_regions: SubCodeBlockTerminalNode.new(self, :moved_regions),
              collection: SubCodeBlockTerminalNode.new(self, :collection),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def moved_regions = @sub_code_blocks[:moved_regions]
          def collection = @sub_code_blocks[:collection]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys)
            { span:, variable:, each_callee:, moved_regions:, collection:, statements:, received_region: }
          end

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            @each_callee = copies.fetch(@each_callee, @each_callee)
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

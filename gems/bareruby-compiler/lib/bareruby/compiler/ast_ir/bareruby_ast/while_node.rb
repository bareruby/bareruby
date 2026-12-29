# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class WhileNode < NodeBase
          attr_reader :begin_modifier
          attr_accessor :type, :received_region

          def initialize(span:, begin_modifier:)
            super(span:)
            @begin_modifier = begin_modifier
            @type = nil
            @received_region = nil
            @sub_code_blocks = {
              moved_regions: SubCodeBlockTerminalNode.new(self, :moved_regions),
              predicate: SubCodeBlockTerminalNode.new(self, :predicate),
              statements: SubCodeBlockTerminalNode.new(self, :statements)
            }
          end

          def moved_regions = @sub_code_blocks[:moved_regions]
          def predicate = @sub_code_blocks[:predicate]
          def statements = @sub_code_blocks[:statements]

          def loop? = true

          def deconstruct_keys(_keys)
            { span:, moved_regions:, predicate:, statements:, begin_modifier:, type:, received_region: }
          end

          def redirect_references(copies)
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RangeNode < NodeBase
          attr_reader :exclude_end
          attr_accessor :type, :region, :records_holder

          def initialize(span:, exclude_end:)
            super(span:)
            @exclude_end = exclude_end
            @type = nil
            @region = nil
            @records_holder = nil
            @sub_code_blocks = {
              left: SubCodeBlockTerminalNode.new(self, :left),
              right: SubCodeBlockTerminalNode.new(self, :right),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def left = @sub_code_blocks[:left]
          def right = @sub_code_blocks[:right]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys)
            { span:, left:, right:, failures:, exclude_end:, type:, region:, records_holder: }
          end

          def redirect_references(copies)
            @region = copies.fetch(@region, @region)
            nil
          end
        end
      end
    end
  end
end

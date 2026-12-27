# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class FailureNode < NodeBase
          attr_reader :callee
          attr_accessor :received_region

          def initialize(span:, callee:)
            super(span:)
            @callee = callee
            @received_region = nil
            @sub_code_blocks = {
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments),
              region_holders: SubCodeBlockTerminalNode.new(self, :region_holders)
            }
          end

          def region_arguments = @sub_code_blocks[:region_arguments]
          def region_holders = @sub_code_blocks[:region_holders]

          def deconstruct_keys(_keys) = { span:, callee:, received_region:, region_arguments:, region_holders: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class YieldNode < NodeBase
          attr_reader :block_parameter
          attr_accessor :callees, :received_region, :type

          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:, block_parameter:)
            super(span:)
            @block_parameter = block_parameter
            @callees = nil
            @received_region = nil
            @type = nil
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments),
              region_holders: SubCodeBlockTerminalNode.new(self, :region_holders),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def region_arguments = @sub_code_blocks[:region_arguments]
          def region_holders = @sub_code_blocks[:region_holders]
          def failures = @sub_code_blocks[:failures]

          def block_call? = true

          def deconstruct_keys(_keys)
            { span:, arguments:, region_arguments:, region_holders:, failures:, block_parameter:, callees:,
              received_region:, type: }
          end

          def redirect_references(copies)
            @block_parameter = copies.fetch(@block_parameter, @block_parameter)
            @callees = @callees&.map { copies.fetch(it, it) }
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

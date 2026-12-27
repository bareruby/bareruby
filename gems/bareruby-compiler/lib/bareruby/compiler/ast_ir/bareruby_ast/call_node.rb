# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CallNode < NodeBase
          attr_reader :name, :safe_navigation, :forwarding, :attribute_write
          attr_accessor :callee, :nil_callee, :failure_class, :nil_failure_class, :type, :received_region

          # The sub code blocks stay one literal per line as in the other node classes.
          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:, name:, safe_navigation:, forwarding:, attribute_write:)
            super(span:)
            @name = name
            @safe_navigation = safe_navigation
            @forwarding = forwarding
            @attribute_write = attribute_write
            @callee = nil
            @nil_callee = nil
            @failure_class = nil
            @nil_failure_class = nil
            @type = nil
            @received_region = nil
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              block: SubCodeBlockTerminalNode.new(self, :block),
              nil_argument_paths: SubCodeBlockTerminalNode.new(self, :nil_argument_paths),
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments),
              region_holders: SubCodeBlockTerminalNode.new(self, :region_holders),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def arguments = @sub_code_blocks[:arguments]
          def block = @sub_code_blocks[:block]
          def nil_argument_paths = @sub_code_blocks[:nil_argument_paths]
          def region_arguments = @sub_code_blocks[:region_arguments]
          def region_holders = @sub_code_blocks[:region_holders]
          def failures = @sub_code_blocks[:failures]

          # rubocop:disable-next Metrics/AbcSize -- one entry gives each field of the node
          def deconstruct_keys(_keys)
            { span:, receiver:, name:, arguments:, block:, nil_argument_paths:, region_arguments:,
              region_holders:, failures:, safe_navigation:, forwarding:, attribute_write:, callee:, nil_callee:,
              failure_class:, nil_failure_class:, type:, received_region: }
          end

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            @nil_callee = copies.fetch(@nil_callee, @nil_callee)
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EmbeddedStatementsNode < NodeBase
          attr_accessor :type, :callee, :nil_callee, :failure_class, :nil_failure_class, :received_region

          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:)
            super
            @type = nil
            @callee = nil
            @nil_callee = nil
            @failure_class = nil
            @nil_failure_class = nil
            @received_region = nil
            @sub_code_blocks = {
              body: SubCodeBlockTerminalNode.new(self, :body),
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def body = @sub_code_blocks[:body]
          def region_arguments = @sub_code_blocks[:region_arguments]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys)
            { span:, body:, region_arguments:, failures:, type:, callee:, nil_callee:, failure_class:,
              nil_failure_class:, received_region: }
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

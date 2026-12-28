# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RaiseExceptionNode < NodeBase
          attr_reader :forwarding
          attr_accessor :exception_class, :callee, :failure_class, :nil_failure_class, :region, :received_region

          # The fields and sub code blocks stay one per line as in the other node classes.
          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @exception_class = nil
            @callee = nil
            @failure_class = nil
            @nil_failure_class = nil
            @region = nil
            @received_region = nil
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              nil_argument_paths: SubCodeBlockTerminalNode.new(self, :nil_argument_paths),
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments),
              failures: SubCodeBlockTerminalNode.new(self, :failures)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def nil_argument_paths = @sub_code_blocks[:nil_argument_paths]
          def region_arguments = @sub_code_blocks[:region_arguments]
          def failures = @sub_code_blocks[:failures]

          def deconstruct_keys(_keys)
            { span:, arguments:, nil_argument_paths:, region_arguments:, failures:, forwarding:, exception_class:,
              callee:, failure_class:, nil_failure_class:, region:, received_region: }
          end

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            @region = copies.fetch(@region, @region)
            @received_region = copies.fetch(@received_region, @received_region)
            nil
          end
        end
      end
    end
  end
end

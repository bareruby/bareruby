# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RaiseExceptionNode < NodeBase
          attr_reader :forwarding
          attr_accessor :exception_class, :callee, :region, :received_region

          def initialize(span:, forwarding:)
            super(span:)
            @forwarding = forwarding
            @exception_class = nil
            @callee = nil
            @region = nil
            @received_region = nil
            @sub_code_blocks = {
              arguments: SubCodeBlockTerminalNode.new(self, :arguments),
              region_arguments: SubCodeBlockTerminalNode.new(self, :region_arguments)
            }
          end

          def arguments = @sub_code_blocks[:arguments]
          def region_arguments = @sub_code_blocks[:region_arguments]

          def deconstruct_keys(_keys)
            { span:, arguments:, region_arguments:, forwarding:, exception_class:, callee:, region:, received_region: }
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

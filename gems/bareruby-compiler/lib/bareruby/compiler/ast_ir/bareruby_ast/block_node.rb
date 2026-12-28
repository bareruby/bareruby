# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BlockNode < NodeBase
          attr_reader :trailing_comma, :return_variable
          attr_accessor :environment

          # The sub code blocks stay one literal per line as in the other node classes.
          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:, trailing_comma:, return_variable:)
            super(span:)
            @trailing_comma = trailing_comma
            @return_variable = return_variable
            @environment = nil
            @sub_code_blocks = {
              positional_parameters: SubCodeBlockTerminalNode.new(self, :positional_parameters),
              keyword_parameters: SubCodeBlockTerminalNode.new(self, :keyword_parameters),
              block_parameter: SubCodeBlockTerminalNode.new(self, :block_parameter),
              region_parameters: SubCodeBlockTerminalNode.new(self, :region_parameters),
              moved_regions: SubCodeBlockTerminalNode.new(self, :moved_regions),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def positional_parameters = @sub_code_blocks[:positional_parameters]
          def keyword_parameters = @sub_code_blocks[:keyword_parameters]
          def block_parameter = @sub_code_blocks[:block_parameter]
          def region_parameters = @sub_code_blocks[:region_parameters]
          def moved_regions = @sub_code_blocks[:moved_regions]
          def body = @sub_code_blocks[:body]
          def body_scope = body.after

          def frame? = true
          def block_literal? = true

          def deconstruct_keys(_keys)
            {
              span:, positional_parameters:, keyword_parameters:, block_parameter:, region_parameters:, moved_regions:,
              body:, trailing_comma:, return_variable:, environment:
            }
          end

          def redirect_references(copies)
            @return_variable = copies.fetch(@return_variable, @return_variable)
            @environment = copies.fetch(@environment, @environment)
            nil
          end
        end
      end
    end
  end
end

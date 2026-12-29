# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class MethodDefinitionNode < NodeBase
          attr_reader :name, :kind, :function, :namespace, :forwarding, :return_variable
          attr_accessor :visibility

          # Every value field fixed when a node is made is a keyword of new, and a method has seven of them.
          # The sub code blocks stay one literal per line as in the other node classes.
          # rubocop:disable-next Metrics/MethodLength, Metrics/ParameterLists
          def initialize(span:, name:, kind:, function:, namespace:, forwarding:, return_variable:)
            super(span:)
            @name = name
            @kind = kind
            @function = function
            @namespace = namespace
            @forwarding = forwarding
            @return_variable = return_variable
            @visibility = nil
            @sub_code_blocks = {
              receiver: SubCodeBlockTerminalNode.new(self, :receiver),
              positional_parameters: SubCodeBlockTerminalNode.new(self, :positional_parameters),
              keyword_parameters: SubCodeBlockTerminalNode.new(self, :keyword_parameters),
              block_parameter: SubCodeBlockTerminalNode.new(self, :block_parameter),
              region_parameters: SubCodeBlockTerminalNode.new(self, :region_parameters),
              moved_regions: SubCodeBlockTerminalNode.new(self, :moved_regions),
              raises: SubCodeBlockTerminalNode.new(self, :raises),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def receiver = @sub_code_blocks[:receiver]
          def positional_parameters = @sub_code_blocks[:positional_parameters]
          def keyword_parameters = @sub_code_blocks[:keyword_parameters]
          def block_parameter = @sub_code_blocks[:block_parameter]
          def region_parameters = @sub_code_blocks[:region_parameters]
          def moved_regions = @sub_code_blocks[:moved_regions]
          def raises = @sub_code_blocks[:raises]
          def body = @sub_code_blocks[:body]
          def body_scope = body.after

          def frame? = true

          def deconstruct_keys(_keys)
            {
              span:, receiver:, name:, kind:, function:, namespace:, forwarding:, return_variable:, visibility:,
              positional_parameters:, keyword_parameters:, block_parameter:, region_parameters:, moved_regions:,
              raises:, body:
            }
          end

          def redirect_references(copies)
            @return_variable = copies.fetch(@return_variable, @return_variable)
            nil
          end
        end
      end
    end
  end
end

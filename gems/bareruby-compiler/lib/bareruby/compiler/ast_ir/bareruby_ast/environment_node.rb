# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EnvironmentNode < NodeBase
          attr_reader :variables
          attr_accessor :number, :outer, :regions, :records_holder

          def initialize(span:, variables:)
            super(span:)
            @variables = variables
            @number = nil
            @outer = nil
            @regions = []
            @records_holder = nil
            @sub_code_blocks = { region_holders: SubCodeBlockTerminalNode.new(self, :region_holders) }
          end

          def region_holders = @sub_code_blocks[:region_holders]

          def deconstruct_keys(_keys)
            { span:, number:, variables:, outer:, regions:, region_holders:, records_holder: }
          end

          def redirect_references(copies)
            @variables = @variables.map { copies.fetch(it, it) }
            @outer = copies.fetch(@outer, @outer)
            @regions = @regions.map { copies.fetch(it, it) }
            nil
          end
        end
      end
    end
  end
end

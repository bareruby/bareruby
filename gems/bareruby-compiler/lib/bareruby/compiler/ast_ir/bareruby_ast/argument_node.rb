# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ArgumentNode < NodeBase
          attr_reader :name
          attr_accessor :parameter

          def initialize(span:, name:)
            super(span:)
            @name = name
            @parameter = nil
            @sub_code_blocks = { value: SubCodeBlockTerminalNode.new(self, :value) }
          end

          def value = @sub_code_blocks[:value]

          def deconstruct_keys(_keys) = { span:, name:, parameter:, value: }

          def redirect_references(copies)
            @parameter = copies.fetch(@parameter, @parameter)
            nil
          end
        end
      end
    end
  end
end

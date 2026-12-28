# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ScopeNode < NodeBase
          def initialize(span:)
            super
            @sub_code_blocks = {
              variables: SubCodeBlockTerminalNode.new(self, :variables),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def variables = @sub_code_blocks[:variables]
          def body = @sub_code_blocks[:body]

          def self_variable
            variable = variables.first
            variable if variable in { name: :self }
          end

          def deconstruct_keys(_keys) = { span:, variables:, body: }
        end
      end
    end
  end
end

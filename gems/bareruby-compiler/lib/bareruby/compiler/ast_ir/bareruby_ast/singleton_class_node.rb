# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SingletonClassNode < NodeBase
          attr_accessor :type

          def initialize(span:)
            super
            @type = nil
            @sub_code_blocks = {
              expression: SubCodeBlockTerminalNode.new(self, :expression),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def expression = @sub_code_blocks[:expression]
          def body = @sub_code_blocks[:body]
          def body_scope = body.after

          def class_definition? = true

          def deconstruct_keys(_keys) = { span:, expression:, body:, type: }
        end
      end
    end
  end
end

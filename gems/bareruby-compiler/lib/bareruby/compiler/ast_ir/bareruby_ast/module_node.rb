# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ModuleNode < NodeBase
          attr_accessor :type

          def initialize(span:)
            super
            @type = nil
            @sub_code_blocks = {
              constant_path: SubCodeBlockTerminalNode.new(self, :constant_path),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def constant_path = @sub_code_blocks[:constant_path]
          def body = @sub_code_blocks[:body]
          def body_scope = body.after

          def class_definition? = true

          def deconstruct_keys(_keys) = { span:, constant_path:, body:, type: }
        end
      end
    end
  end
end

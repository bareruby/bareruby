# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassNode < NodeBase
          attr_accessor :type, :ancestors

          def initialize(span:)
            super
            @type = nil
            @ancestors = nil
            @sub_code_blocks = {
              constant_path: SubCodeBlockTerminalNode.new(self, :constant_path),
              superclass: SubCodeBlockTerminalNode.new(self, :superclass),
              body: SubCodeBlockTerminalNode.new(self, :body)
            }
          end

          def constant_path = @sub_code_blocks[:constant_path]
          def superclass = @sub_code_blocks[:superclass]
          def body = @sub_code_blocks[:body]
          def body_scope = body.after

          def class_definition? = true

          def deconstruct_keys(_keys) = { span:, constant_path:, superclass:, body:, type:, ancestors: }
        end
      end
    end
  end
end

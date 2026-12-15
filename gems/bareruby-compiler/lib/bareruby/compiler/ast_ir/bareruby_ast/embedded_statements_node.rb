# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EmbeddedStatementsNode < NodeBase
          attr_accessor :type, :callee, :nil_callee

          def initialize(span:)
            super
            @type = nil
            @callee = nil
            @nil_callee = nil
            @sub_code_blocks = { body: SubCodeBlockTerminalNode.new(self, :body) }
          end

          def body = @sub_code_blocks[:body]

          def deconstruct_keys(_keys) = { span:, body:, type:, callee:, nil_callee: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            @nil_callee = copies.fetch(@nil_callee, @nil_callee)
            nil
          end
        end
      end
    end
  end
end

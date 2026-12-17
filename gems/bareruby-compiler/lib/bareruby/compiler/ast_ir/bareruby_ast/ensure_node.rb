# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EnsureNode < NodeBase
          attr_accessor :kind, :source, :target, :exception_class

          def initialize(span:)
            super
            @kind = nil
            @source = nil
            @target = nil
            @exception_class = nil
            @sub_code_blocks[:variables] = SubCodeBlockTerminalNode.new(self, :variables)
            @sub_code_blocks[:statements] = SubCodeBlockTerminalNode.new(self, :statements)
          end

          def variables = @sub_code_blocks[:variables]
          def statements = @sub_code_blocks[:statements]

          def deconstruct_keys(_keys)
            { span:, kind:, source:, target:, exception_class:, variables:, statements: }
          end

          def redirect_references(copies)
            @source = copies.fetch(@source, @source)
            @target = copies.fetch(@target, @target)
            nil
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SubCodeBlockTerminalNode < NodeBase
          attr_accessor :reachable, :restores_stack_position, :keeps_exception_region

          def initialize(parent, sub_code_block_name)
            super(span: nil)
            @parent = parent
            @sub_code_block_name = sub_code_block_name
            @before = self
            @after = self
            @reachable = nil
            @restores_stack_position = false
            @keeps_exception_region = false
          end

          def terminal? = true

          private

          def initialize_copy(source)
            super
            @sub_code_block_name = source.sub_code_block_name
            @before = self
            @after = self
          end
        end
      end
    end
  end
end

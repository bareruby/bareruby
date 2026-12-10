# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SubCodeBlockTerminalNode < NodeBase
          attr_accessor :reachable

          def initialize(parent, sub_code_block_name)
            super(span: nil)
            @parent = parent
            @sub_code_block_name = sub_code_block_name
            @before = self
            @after = self
            @reachable = nil
          end

          def terminal? = true
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CaseNode < NodeBase
          attr_accessor :type

          def initialize(span:)
            super
            @type = nil
            @sub_code_blocks = {
              predicate: SubCodeBlockTerminalNode.new(self, :predicate),
              conditions: SubCodeBlockTerminalNode.new(self, :conditions),
              else_clause: SubCodeBlockTerminalNode.new(self, :else_clause)
            }
          end

          def predicate = @sub_code_blocks[:predicate]
          def conditions = @sub_code_blocks[:conditions]
          def else_clause = @sub_code_blocks[:else_clause]

          def deconstruct_keys(_keys) = { span:, predicate:, conditions:, else_clause:, type: }
        end
      end
    end
  end
end

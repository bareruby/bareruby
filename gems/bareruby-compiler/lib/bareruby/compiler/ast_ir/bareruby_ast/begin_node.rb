# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BeginNode < NodeBase
          sub_code_blocks :moved_regions, :statements, :rescue_clauses, :else_clause, :ensure_clause
          value :type, keyword: false
          reference :received_region, keyword: false
          value :completes, keyword: false

          # Only this class omits a sub code block, so it is removed here instead of by an option of the declaration.
          def initialize(span:, else_present:)
            super(span:)
            @sub_code_blocks.delete(:else_clause) unless else_present
          end
        end
      end
    end
  end
end

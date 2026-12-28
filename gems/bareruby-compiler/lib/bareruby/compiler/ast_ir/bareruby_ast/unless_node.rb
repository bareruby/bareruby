# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class UnlessNode < NodeBase
          sub_code_blocks :predicate, :statements, :else_clause
        end
      end
    end
  end
end

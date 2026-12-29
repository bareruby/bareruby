# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RescueNode < NodeBase
          sub_code_blocks :exceptions, :variables, :statements, :ensure_clauses
          reference :variable
          value :exception_class, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

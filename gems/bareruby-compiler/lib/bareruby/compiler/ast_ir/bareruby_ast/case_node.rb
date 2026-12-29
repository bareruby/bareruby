# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CaseNode < NodeBase
          sub_code_blocks :predicate, :conditions, :else_clause
          value :type, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

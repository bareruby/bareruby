# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class PrimitiveCallNode < NodeBase
          sub_code_blocks :arguments, :failures
          value :name
          value :records_holder, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

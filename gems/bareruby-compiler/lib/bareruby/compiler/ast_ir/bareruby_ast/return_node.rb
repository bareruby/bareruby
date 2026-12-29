# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ReturnNode < NodeBase
          sub_code_blocks :value, :failures
          reference :target, writer: true
          reference :running_variable, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

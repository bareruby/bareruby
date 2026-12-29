# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ArgumentNode < NodeBase
          sub_code_blocks :value
          value :name
          reference :parameter, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassVariableReadNode < NodeBase
          sub_code_blocks :failures
          value :name
          value :type, keyword: false
          value :owners, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

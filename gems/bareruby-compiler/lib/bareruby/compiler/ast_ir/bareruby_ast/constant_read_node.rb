# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ConstantReadNode < NodeBase
          sub_code_blocks :receiver, :failures
          value :name
          value :qualified
          value :type, keyword: false
          value :owners, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

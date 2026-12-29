# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ArrayNode < NodeBase
          sub_code_blocks :elements
          value :type, keyword: false
          reference :region, keyword: false
          value :records_holder, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

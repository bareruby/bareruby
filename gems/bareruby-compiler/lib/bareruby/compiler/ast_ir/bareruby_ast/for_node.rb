# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ForNode < NodeBase
          sub_code_blocks :moved_regions, :collection, :statements
          reference :variable
          reference :each_callee, keyword: false
          reference :received_region, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

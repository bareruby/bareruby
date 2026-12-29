# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class WhileNode < NodeBase
          sub_code_blocks :moved_regions, :predicate, :statements
          value :begin_modifier
          value :type, keyword: false
          reference :received_region, keyword: false
          value :completes, keyword: false

          def loop? = true
        end
      end
    end
  end
end

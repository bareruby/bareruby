# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class YieldNode < NodeBase
          sub_code_blocks :arguments, :region_arguments, :region_holders, :failures
          reference :block_parameter
          reference :callees, keyword: false
          reference :received_region, keyword: false
          value :type, keyword: false
          value :completes, keyword: false

          def block_call? = true
        end
      end
    end
  end
end

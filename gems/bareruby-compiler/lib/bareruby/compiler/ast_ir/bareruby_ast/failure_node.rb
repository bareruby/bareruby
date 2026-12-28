# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class FailureNode < NodeBase
          sub_code_blocks :region_arguments, :region_holders
          reference :callee
          reference :received_region, keyword: false
        end
      end
    end
  end
end

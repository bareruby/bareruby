# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RegionHolderNode < NodeBase
          sub_code_blocks :base
          value :path
        end
      end
    end
  end
end

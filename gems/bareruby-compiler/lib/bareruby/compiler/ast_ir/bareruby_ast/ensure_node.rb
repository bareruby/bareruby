# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EnsureNode < NodeBase
          sub_code_blocks :variables, :statements
          value :kind, keyword: false
          reference :source, keyword: false
          reference :target, keyword: false
          value :exception_class, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

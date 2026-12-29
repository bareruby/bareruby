# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SingletonClassNode < NodeBase
          sub_code_blocks :expression, :body
          value :type, keyword: false
          value :completes, keyword: false

          def body_scope = body.after

          def class_definition? = true
        end
      end
    end
  end
end

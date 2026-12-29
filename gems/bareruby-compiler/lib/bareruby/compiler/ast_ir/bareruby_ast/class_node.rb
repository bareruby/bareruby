# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassNode < NodeBase
          sub_code_blocks :constant_path, :superclass, :body
          value :type, keyword: false
          value :ancestors, keyword: false
          value :completes, keyword: false

          def body_scope = body.after

          def class_definition? = true
        end
      end
    end
  end
end

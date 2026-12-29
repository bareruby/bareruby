# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ScopeNode < NodeBase
          sub_code_blocks :variables, :body
          value :completes, keyword: false

          def self_variable
            variable = variables.first
            variable if variable in { name: :self }
          end
        end
      end
    end
  end
end

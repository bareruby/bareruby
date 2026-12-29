# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class EnvironmentNode < NodeBase
          sub_code_blocks :region_holders
          value :number, keyword: false
          reference :variables
          reference :outer, keyword: false
          reference :regions, keyword: false
          value :records_holder, keyword: false

          # The default of a declaration is a literal such as nil or false, so the Array is made here.
          def initialize(span:, variables:)
            super
            @regions = []
          end
        end
      end
    end
  end
end

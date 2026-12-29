# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class BlockNode < NodeBase
          sub_code_blocks :positional_parameters, :keyword_parameters, :block_parameter, :region_parameters,
                          :moved_regions, :body
          value :trailing_comma
          reference :return_variable
          reference :environment, keyword: false
          value :completes, keyword: false

          def body_scope = body.after

          def frame? = true
          def block_literal? = true
        end
      end
    end
  end
end

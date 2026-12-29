# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class MethodDefinitionNode < NodeBase
          sub_code_blocks :receiver, :positional_parameters, :keyword_parameters, :block_parameter, :region_parameters,
                          :moved_regions, :raises, :body
          value :name
          value :kind
          value :function
          value :namespace
          value :forwarding
          reference :return_variable
          value :visibility, keyword: false
          value :completes, keyword: false
          value :called, keyword: false

          def body_scope = body.after

          def frame? = true
        end
      end
    end
  end
end

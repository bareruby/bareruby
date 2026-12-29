# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CallNode < NodeBase
          sub_code_blocks :receiver, :arguments, :block, :nil_argument_paths, :region_arguments, :region_holders,
                          :failures
          value :name
          value :safe_navigation
          value :forwarding
          value :attribute_write
          reference :callee, keyword: false
          reference :nil_callee, keyword: false
          value :failure_class, keyword: false
          value :nil_failure_class, keyword: false
          value :type, keyword: false
          reference :received_region, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

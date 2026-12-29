# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RaiseExceptionNode < NodeBase
          sub_code_blocks :arguments, :nil_argument_paths, :region_arguments, :failures
          value :forwarding
          value :exception_class, keyword: false
          reference :callee, keyword: false
          value :failure_class, keyword: false
          value :nil_failure_class, keyword: false
          reference :region, keyword: false
          reference :received_region, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "trace_reachable_code/member_type_check"
require_relative "trace_reachable_code/reachable_code"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class TraceReachableCode
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            ReachableCode.new(@result.root).trace
            MemberTypeCheck.new(@result.root).check

            self
          end
        end
      end
    end
  end
end

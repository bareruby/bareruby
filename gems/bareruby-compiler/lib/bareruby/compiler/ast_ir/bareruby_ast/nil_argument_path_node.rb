# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NilArgumentPathNode < NodeBase
          attr_reader :nil_arguments, :callee

          def initialize(span:, nil_arguments:, callee:)
            super(span:)
            @nil_arguments = nil_arguments
            @callee = callee
          end

          def deconstruct_keys(_keys) = { span:, nil_arguments:, callee: }

          def redirect_references(copies)
            @callee = copies.fetch(@callee, @callee)
            nil
          end
        end
      end
    end
  end
end

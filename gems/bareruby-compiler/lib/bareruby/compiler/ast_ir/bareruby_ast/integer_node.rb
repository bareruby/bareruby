# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class IntegerNode < NodeBase
          attr_reader :value

          def initialize(span:, value:)
            super(span:)
            @value = value
          end

          def deconstruct_keys(_keys) = { span:, value: }
        end
      end
    end
  end
end

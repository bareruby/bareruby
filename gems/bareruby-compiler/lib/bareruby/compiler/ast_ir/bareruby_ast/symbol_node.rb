# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SymbolNode < NodeBase
          attr_reader :value
          attr_accessor :id

          def initialize(span:, value:)
            super(span:)
            @value = value
            @id = nil
          end

          def deconstruct_keys(_keys) = { span:, value:, id: }
        end
      end
    end
  end
end

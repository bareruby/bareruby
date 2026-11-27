# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class LocalVariableTargetNode < NodeBase
          attr_reader :name, :depth

          def initialize(span:, name:, depth:)
            super(span:)
            @name = name
            @depth = depth
          end

          def deconstruct_keys(_keys) = { span:, name:, depth: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class InstanceVariableTargetNode < NodeBase
          attr_reader :name

          def initialize(span:, name:)
            super(span:)
            @name = name
          end

          def deconstruct_keys(_keys) = { span:, name: }
        end
      end
    end
  end
end

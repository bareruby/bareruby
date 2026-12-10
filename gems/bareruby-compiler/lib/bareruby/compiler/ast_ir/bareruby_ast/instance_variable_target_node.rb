# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class InstanceVariableTargetNode < NodeBase
          attr_reader :name
          attr_accessor :type

          def initialize(span:, name:)
            super(span:)
            @name = name
            @type = nil
          end

          def deconstruct_keys(_keys) = { span:, name:, type: }
        end
      end
    end
  end
end

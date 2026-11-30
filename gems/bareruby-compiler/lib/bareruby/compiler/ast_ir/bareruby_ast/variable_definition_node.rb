# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class VariableDefinitionNode < NodeBase
          attr_reader :name
          attr_accessor :type, :class_definition

          def initialize(span:, name:)
            super(span:)
            @name = name
            @type = nil
            @class_definition = nil
          end

          def deconstruct_keys(_keys) = { span:, name:, type:, class_definition: }
        end
      end
    end
  end
end

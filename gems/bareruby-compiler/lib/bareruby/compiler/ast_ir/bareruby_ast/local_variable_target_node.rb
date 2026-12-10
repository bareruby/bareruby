# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class LocalVariableTargetNode < NodeBase
          attr_reader :variable
          attr_accessor :type

          def initialize(span:, variable:)
            super(span:)
            @variable = variable
            @type = nil
          end

          def deconstruct_keys(_keys) = { span:, variable:, type: }

          def redirect_references(copies)
            @variable = copies.fetch(@variable, @variable)
            nil
          end
        end
      end
    end
  end
end

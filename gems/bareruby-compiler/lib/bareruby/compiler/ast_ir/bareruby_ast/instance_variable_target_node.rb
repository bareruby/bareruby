# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class InstanceVariableTargetNode < NodeBase
          attr_reader :name
          attr_accessor :type, :records_holder

          def initialize(span:, name:)
            super(span:)
            @name = name
            @type = nil
            @records_holder = nil
          end

          def deconstruct_keys(_keys) = { span:, name:, type:, records_holder: }
        end
      end
    end
  end
end

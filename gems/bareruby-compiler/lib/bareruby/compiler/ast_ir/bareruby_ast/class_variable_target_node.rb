# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassVariableTargetNode < NodeBase
          attr_reader :name
          attr_accessor :type, :owners

          def initialize(span:, name:)
            super(span:)
            @name = name
            @type = nil
            @owners = nil
          end

          def deconstruct_keys(_keys) = { span:, name:, type:, owners: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ConstantTargetNode < NodeBase
          attr_reader :name, :lexical_scope

          def initialize(span:, name:, lexical_scope:)
            super(span:)
            @name = name
            @lexical_scope = lexical_scope
          end

          def deconstruct_keys(_keys) = { span:, name:, lexical_scope: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NativeDefNode < NodeBase
          attr_reader :name, :function, :signature

          def initialize(span:, name:, function:, signature:)
            super(span:)
            @name = name
            @function = function
            @signature = signature
          end

          def deconstruct_keys(_keys) = { span:, name:, function:, signature: }
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ExceptionRegionNode < NodeBase
          attr_reader :type

          def initialize(span:, type:)
            super(span:)
            @type = type
          end

          def deconstruct_keys(_keys) = { span:, type: }
        end
      end
    end
  end
end

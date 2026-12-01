# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RetryNode < NodeBase
          attr_reader :target

          def initialize(span:, target:)
            super(span:)
            @target = target
          end

          def deconstruct_keys(_keys) = { span:, target: }

          def redirect_references(copies)
            @target = copies.fetch(@target, @target)
            nil
          end
        end
      end
    end
  end
end

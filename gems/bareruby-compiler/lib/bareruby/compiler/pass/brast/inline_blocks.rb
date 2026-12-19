# frozen_string_literal: true

require_relative "inline_blocks/block_inliner"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InlineBlocks
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            BlockInliner.new(@result.root).inline

            self
          end
        end
      end
    end
  end
end

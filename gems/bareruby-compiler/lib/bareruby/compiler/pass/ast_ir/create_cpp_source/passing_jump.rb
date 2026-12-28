# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # A jump out of a block that goes on from a call, after the function of the call has returned.
          class PassingJump
            # The parent is the call, so that the jump is at the place of the call in the tree.
            attr_reader :parent, :kind, :target

            def initialize(call, kind, target)
              @parent = call
              @kind = kind
              @target = target
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # A jump out of a block that goes on from a call, after the function of the call has returned.
          class PassingJump
            # The parent is the call, so that the jump is at the place of the call in the tree. It is the return or the
            # break around the call when both of them run the same code on the way.
            attr_reader :parent, :kind, :target

            def initialize(parent, kind, target)
              @parent = parent
              @kind = kind
              @target = target
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class MovedRegionNode < NodeBase
          reference :region
          reference :destinations
        end
      end
    end
  end
end

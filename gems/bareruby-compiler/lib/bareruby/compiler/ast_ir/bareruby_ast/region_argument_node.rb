# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RegionArgumentNode < NodeBase
          reference :parameter
          reference :region
        end
      end
    end
  end
end

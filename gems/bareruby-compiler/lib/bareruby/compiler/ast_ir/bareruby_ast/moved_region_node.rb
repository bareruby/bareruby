# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class MovedRegionNode < NodeBase
          reference :region
          reference :destinations
          reference :stale_variables, keyword: false

          # The default of a declaration is a literal such as nil or false, so the Array is made here.
          def initialize(span:, region:, destinations:)
            super
            @stale_variables = []
          end
        end
      end
    end
  end
end

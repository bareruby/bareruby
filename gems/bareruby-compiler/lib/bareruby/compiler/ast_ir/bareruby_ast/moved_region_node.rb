# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class MovedRegionNode < NodeBase
          attr_reader :region, :destinations

          def initialize(span:, region:, destinations:)
            super(span:)
            @region = region
            @destinations = destinations
          end

          def deconstruct_keys(_keys) = { span:, region:, destinations: }

          def redirect_references(copies)
            @region = copies.fetch(@region, @region)
            @destinations = @destinations.map { copies.fetch(it, it) }
            nil
          end
        end
      end
    end
  end
end

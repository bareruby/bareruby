# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class RegionArgumentNode < NodeBase
          attr_reader :parameter, :region

          def initialize(span:, parameter:, region:)
            super(span:)
            @parameter = parameter
            @region = region
          end

          def deconstruct_keys(_keys) = { span:, parameter:, region: }

          def redirect_references(copies)
            @parameter = copies.fetch(@parameter, @parameter)
            @region = copies.fetch(@region, @region)
            nil
          end
        end
      end
    end
  end
end

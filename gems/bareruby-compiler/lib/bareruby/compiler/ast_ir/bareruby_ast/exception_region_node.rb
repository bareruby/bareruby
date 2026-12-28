# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ExceptionRegionNode < NodeBase
          value :type
        end
      end
    end
  end
end

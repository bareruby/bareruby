# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SymbolNode < NodeBase
          value :value
          value :id, keyword: false
        end
      end
    end
  end
end

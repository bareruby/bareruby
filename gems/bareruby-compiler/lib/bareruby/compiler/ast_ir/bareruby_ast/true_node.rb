# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class TrueNode < NodeBase
          value :completes, keyword: false
        end
      end
    end
  end
end

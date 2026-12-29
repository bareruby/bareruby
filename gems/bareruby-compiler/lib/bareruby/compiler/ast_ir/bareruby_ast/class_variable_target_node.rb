# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassVariableTargetNode < NodeBase
          value :name
          value :type, keyword: false
          value :owners, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

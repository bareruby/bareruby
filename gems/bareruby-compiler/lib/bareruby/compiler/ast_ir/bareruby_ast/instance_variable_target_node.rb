# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class InstanceVariableTargetNode < NodeBase
          value :name
          value :type, keyword: false
          value :records_holder, keyword: false
          value :completes, keyword: false
        end
      end
    end
  end
end

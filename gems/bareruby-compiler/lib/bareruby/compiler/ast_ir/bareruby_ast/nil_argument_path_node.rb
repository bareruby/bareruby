# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class NilArgumentPathNode < NodeBase
          value :nil_arguments
          reference :callee
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class CaseSubjectNode < NodeBase
          def deconstruct_keys(_keys) = { span: }
        end
      end
    end
  end
end

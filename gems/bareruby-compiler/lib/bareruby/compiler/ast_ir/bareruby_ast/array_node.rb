# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ArrayNode < NodeBase
          attr_accessor :type, :region, :records_holder

          def initialize(span:)
            super
            @type = nil
            @region = nil
            @records_holder = nil
            @sub_code_blocks = { elements: SubCodeBlockTerminalNode.new(self, :elements) }
          end

          def elements = @sub_code_blocks[:elements]

          def deconstruct_keys(_keys) = { span:, elements:, type:, region:, records_holder: }

          def redirect_references(copies)
            @region = copies.fetch(@region, @region)
            nil
          end
        end
      end
    end
  end
end

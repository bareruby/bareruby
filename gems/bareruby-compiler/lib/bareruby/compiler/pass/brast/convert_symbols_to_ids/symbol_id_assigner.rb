# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class ConvertSymbolsToIDs
          class SymbolIDAssigner
            def initialize(root)
              @root = root
              @ids = {}
            end

            def assign
              assign_children(@root)
              nil
            end

            private

            def assign_children(node)
              node.id = @ids[node.value] ||= @ids.size + 1 if node.is_a?(AST::SymbolNode)
              terminals(node).each { |terminal| terminal.each { assign_children(it) } }
            end

            def terminals(node)
              node.deconstruct_keys(nil).values.grep(AST::SubCodeBlockTerminalNode)
            end
          end
        end
      end
    end
  end
end

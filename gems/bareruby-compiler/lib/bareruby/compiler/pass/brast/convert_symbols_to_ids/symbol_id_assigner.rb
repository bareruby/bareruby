# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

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
              node.id = @ids[node.value] ||= @ids.size + 1 if node.is_a?(Compiler::ASTIR::BareRubyAST::SymbolNode)
              terminals(node).each do |terminal|
                child = terminal.after
                until child.terminal?
                  assign_children(child)
                  child = child.after
                end
              end
            end

            def terminals(node)
              node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode)
            end
          end
        end
      end
    end
  end
end

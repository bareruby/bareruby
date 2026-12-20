# frozen_string_literal: true

require_relative "convert_symbols_to_ids/symbol_id_assigner"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class ConvertSymbolsToIDs
          attr_reader :result

          def initialize(bareruby_ast)
            @result = bareruby_ast
          end

          def run
            SymbolIDAssigner.new(@result.root).assign

            self
          end
        end
      end
    end
  end
end

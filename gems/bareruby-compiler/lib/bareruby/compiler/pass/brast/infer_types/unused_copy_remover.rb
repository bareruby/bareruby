# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class UnusedCopyRemover
            def initialize(inferred, copies, mismatched_callees)
              @inferred = inferred
              @instances, @rescue_copies, @ensure_copies = copies
              @mismatched_callees = mismatched_callees
            end

            def remove
              remove_unused_instances
              redirect_mismatched_callees
            end

            private

            def remove_unused_instances
              @instances.each_value do |instances|
                instances.each_value { it.delete unless @inferred.key?(it) }
              end
              @rescue_copies.each_value do |copies|
                copies.each_value { it.delete unless @inferred.key?(it) }
              end
              @ensure_copies.each_value do |copies|
                copies.each_value { it.delete unless @inferred.key?(it) }
              end
              nil
            end

            def redirect_mismatched_callees
              @mismatched_callees.each do |node, field|
                method_definition = node.public_send(field)
                next if @inferred.key?(method_definition) || !@instances.key?(method_definition)

                node.public_send(:"#{field}=", @instances[method_definition].values.find { @inferred.key?(it) })
              end
              nil
            end
          end
        end
      end
    end
  end
end

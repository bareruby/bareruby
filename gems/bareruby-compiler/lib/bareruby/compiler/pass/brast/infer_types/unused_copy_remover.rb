# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class UnusedCopyRemover
            def initialize(root, inferred, copies, mismatched_callees)
              @root = root
              @inferred = inferred
              @instances, @rescue_copies, @ensure_copies = copies
              @mismatched_callees = mismatched_callees
            end

            # A block leaves the tree only inside an unused copy, so a tree without one is not walked again.
            def remove
              remove_unused_instances
              redirect_mismatched_callees
              remove_detached_callees if unused_copy?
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

            def unused_copy?
              tables = [@instances, @rescue_copies, @ensure_copies]
              tables.any? { |table| table.each_value.any? { |copies| copies.each_value.any? { !@inferred.key?(it) } } }
            end

            def remove_detached_callees
              @root.each_descendant do |node|
                next unless node.block_call? && node.callees

                node.callees = node.callees.select { it.inside?(@root) }
              end
              nil
            end
          end
        end
      end
    end
  end
end

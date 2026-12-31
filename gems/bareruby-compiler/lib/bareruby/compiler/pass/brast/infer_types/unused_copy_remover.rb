# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class UnusedCopyRemover
            def initialize(root, inferred, copies, mismatched_callees, ensure_sources)
              @root = root
              @inferred = inferred
              @instances, @rescue_copies, @ensure_copies = copies
              @mismatched_callees = mismatched_callees
              @ensure_sources = ensure_sources
            end

            # A block leaves the tree only inside an unused copy, so a tree without one is not walked again.
            def remove
              remove_unused_instances
              redirect_mismatched_callees
              return unless unused_copy?

              remove_unused_ensures
              replace_detached_sources
              remove_detached_callees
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

            # A jump is always inside its target, so the jumps to a removed copy left the tree with it, and the clauses
            # for them never run. Taking out such a clause can remove the target or the sources of another one.
            def remove_unused_ensures
              until (unused = @ensure_sources.reject { |ensure_node, sources| used?(ensure_node, sources) }).empty?
                unused.each_key do |ensure_node|
                  ensure_node.delete
                  @ensure_sources.delete(ensure_node)
                end
              end
              nil
            end

            def used?(ensure_node, sources)
              target = ensure_node.target
              (target.nil? || target.inside?(@root)) && sources.any? { it.inside?(@root) }
            end

            # One clause runs for every exception of its class, and any node that raises one can be its source.
            def replace_detached_sources
              @ensure_sources.each do |ensure_node, sources|
                ensure_node.source = sources.find { it.inside?(@root) } unless ensure_node.source.inside?(@root)
              end
              nil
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

# frozen_string_literal: true

require_relative "../../../pass"
require_relative "assignment_order"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class ClauseVariableSeparator
            def initialize(nodes)
              @nodes = nodes
              @order = AssignmentOrder.new
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method moves every local variable that each of its rescue clauses uses up into those clauses
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method moves every local variable that each of its rescue clauses uses up into those clauses
            def separate
              references = {}.compare_by_identity
              @nodes.each do |node|
                variables = node.deconstruct_keys(nil).values.grep(AST::VariableDefinitionNode)
                variables.each { (references[it] ||= []) << node }
              end
              retry_targets = @nodes.grep(AST::RetryNode).map(&:target)
              cleanup_bodies = @nodes.grep(AST::BeginNode).reject do |body|
                retry_targets.include?(body) ||
                  body.rescue_clauses.after.terminal? || body.ensure_clause.after.terminal?
              end
              @nodes.grep(AST::ScopeNode).each do |scope|
                scope.variables.each do |variable|
                  refs = references.fetch(variable, [])
                  fallback, specialized = refs.partition do |reference|
                    cleanup_bodies.any? { |body| reference.inside?(body.ensure_clause.after) }
                  end
                  targets = clause_targets(variable, specialized)
                  fallback_covered = fallback.all? do |reference|
                    targets&.keys&.any? { reference.inside?(it.parent.ensure_clause.after) }
                  end
                  next unless fallback_covered && targets&.keys&.all? { @order.assigned_before_reads?(variable, it) }

                  targets.each do |clause, clause_references|
                    definition = AST::VariableDefinitionNode.new(span: variable.span, name: variable.name)
                    clause.variables.insert_before(definition)
                    copies = {}.compare_by_identity
                    copies[variable] = definition
                    clause_references.each { it.redirect_references(copies) }
                  end
                  variable.delete if fallback.empty?
                end
              end
              nil
            end

            private

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows every reference up to its scope to find the outermost rescue clause that holds a reference directly
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows every reference up to its scope to find the outermost rescue clause that holds a reference directly
            def clause_targets(variable, references)
              return if references.empty?

              chains = references.map do |reference|
                chain = []
                in_block = false
                node = reference
                until node.nil? || node.equal?(variable.parent)
                  parent = node.parent
                  in_block ||= parent&.block_literal?
                  if parent.is_a?(AST::RescueNode) && %i[statements ensure_clauses].include?(node.sub_code_block_name)
                    chain << [parent, in_block]
                  end
                  node = parent
                end
                chain unless node.nil?
              end
              return if chains.any? { it.nil? || it.empty? }

              direct = chains.to_h { [it.first.first, true] }.compare_by_identity
              selected = chains.map { |chain| chain.rfind { direct.key?(it.first) } }
              return if selected.any?(&:last)

              targets = {}.compare_by_identity
              references.zip(selected).each { |reference, selection| (targets[selection.first] ||= []) << reference }
              targets
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "../../../pass"
require_relative "clause_variable_separator"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          class RescueVariableSeparator
            def initialize(root)
              @root = root
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method moves the definition of every exception variable into the rescue clauses that receive it
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method moves the definition of every exception variable into the rescue clauses that receive it
            def separate
              nodes = []
              pending = [@root]
              until pending.empty?
                node = pending.pop
                nodes << node
                if node.is_a?(AST::RescueNode)
                  cleanup = node.parent.ensure_clause.after
                  node.ensure_clauses.insert_before(cleanup.duplicate) unless cleanup.terminal?
                end
                node.sub_code_blocks.each_value do |terminal_node|
                  child = terminal_node.after
                  until child.terminal?
                    pending << child
                    child = child.after
                  end
                end
              end
              variables = nodes.grep(AST::RescueNode).filter_map(&:variable).uniq
              variables.each do |variable|
                references = nodes.select { |node| node.references.any? { it.equal?(variable) } }
                clauses = {}.compare_by_identity
                outside = []
                references.each do |reference|
                  clause = [reference, *reference.each_ancestor].find do |node|
                    node.is_a?(AST::RescueNode) && node.variable.equal?(variable)
                  end
                  clause ? (clauses[clause] ||= []) << reference : outside << reference
                end
                direct = clauses.keys.map(&:parent).uniq
                next unless outside.all? { |reference| direct.any? { reference.inside?(it.ensure_clause.after) } }

                clauses.each do |clause, clause_references|
                  definition = AST::VariableDefinitionNode.new(span: variable.span, name: variable.name)
                  clause.variables.insert_before(definition)
                  copies = {}.compare_by_identity
                  copies[variable] = definition
                  clause_references.each { it.redirect_references(copies) }
                end
                variable.delete if outside.empty?
              end
              ClauseVariableSeparator.new(nodes).separate
            end
          end
        end
      end
    end
  end
end

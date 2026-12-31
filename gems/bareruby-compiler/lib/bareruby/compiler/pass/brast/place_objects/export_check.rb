# frozen_string_literal: true

require_relative "../../../pass"
require_relative "node_roles"
require_relative "object_references"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          class ExportCheck
            # These nodes only pass a value on, so an exception that reaches one of them is not used there.
            PASSING_NODES = [
              AST::ClassNode,
              AST::ModuleNode,
              AST::SingletonClassNode,
              AST::BeginNode,
              AST::IfNode,
              AST::UnlessNode,
              AST::CaseNode,
              AST::AndNode,
              AST::OrNode,
              AST::RescueModifierNode,
              AST::WhileNode,
              AST::UntilNode,
              AST::ForNode,
              AST::WriteNode,
              AST::OrWriteNode,
              AST::AndWriteNode
            ].freeze

            def initialize(sites, flows, direct_flows, other_object_reads)
              @sites = sites
              @flows = flows
              @direct_flows = direct_flows
              @other_object_reads = other_object_reads
            end

            # The handling of an exception ends with the rescue clause and its ensure clause, so nothing may use the
            # exception later. An exception that is raised again starts another handling.
            def check
              @sites.clauses.values.flatten.each { check_clause(it) unless NodeRoles.in_unused_clause?(it) }
            end

            private

            def check_clause(clause)
              stale = stale_read(clause)
              fail_export(clause, stale.span.start_line) if stale
              @sites.reads_of(clause.variable).each do |read|
                next unless @flows.followed?(read, clause)

                line = read.inside?(clause) ? exporting_line(read, clause) : read.span.start_line
                fail_export(clause, line) if line
              end
            end

            # InferTypes gives every rescue clause its own variable, so these reads are of another variable of the same
            # name. When the begin runs again, its ensure clause reads the exception of an earlier round. A rescue
            # clause around the begin reads the exception after the begin.
            def stale_read(clause)
              reads = @sites.reads.values.flatten.grep(AST::LocalVariableReadNode)
              reads.find do |read|
                read.variable.name == clause.variable.name && !NodeRoles.in_unused_clause?(read) &&
                  (reads_in_ensure?(read, clause) || reads_in_outer_clause?(read, clause))
              end
            end

            def reads_in_ensure?(read, clause)
              in_ensure_clause?(read, clause.parent) && @flows.reads_earlier_round?(read, clause)
            end

            def reads_in_outer_clause?(read, clause)
              outer = read.variable.parent
              return false if !outer.is_a?(AST::RescueNode) || outer.equal?(clause)

              clause.inside?(outer) && ObjectReferences.reference?(read.type) && @flows.runs_after?(read, clause)
            end

            def in_ensure_clause?(node, begin_node)
              child = [node, *node.each_ancestor].find { it.parent.equal?(begin_node) }
              child&.sub_code_block_name == :ensure_clause
            end

            # The first search follows every read of a variable that takes the exception, so it can find a use of
            # another object. Each search after it leaves out the reads that take another object, until it finds no use
            # or no such read.
            def exporting_line(read, clause, other_reads = {}.compare_by_identity)
              flows = exporting_flows(read, clause, other_reads)
              line = first_use(flows, read, clause, other_reads)
              found = line ? @other_object_reads.find(flows) : []
              return line if found.empty?

              found.each { other_reads[it] = true }
              exporting_line(read, clause, other_reads)
            end

            # The line is the first use after the clause. An object that the program made before the clause and that the
            # clause stores the exception in is not such a use, so then the line is the read in the clause.
            def first_use(flows, read, clause, other_reads)
              users = users_after(flows, clause, other_reads)
              return if users.empty? && flows.all? { |_, _, stored| stored.empty? }

              later = users.select { it.is_a?(AST::LocalVariableReadNode) || @flows.follows?(it, clause) }
              (later.min_by { @sites.order.fetch(it) } || read).span.start_line
            end

            def users_after(flows, clause, other_reads)
              nodes = flows.flat_map { |positions, reached| positions + reached.keys }.reject { other_reads.key?(it) }
              @other_object_reads.reject_handled(nodes.select { uses_later?(it, clause) }, flows, clause)
            end

            # A block or a lambda that reads the exception takes it along. Its calls give the exception only when its
            # value does.
            def exporting_flows(read, clause, other_reads)
              flows = [@flows.flow([read], [], [], clause, other_reads)]
              literal = NodeRoles.definition(read)
              while literal&.inside?(clause)
                called = flows.last.fetch(1).key?(NodeRoles.result(literal))
                flows << (called ? @flows : @direct_flows).flow([literal], [], [], clause, other_reads)
                literal = NodeRoles.definition(literal)
              end
              flows
            end

            def fail_export(clause, line)
              handled = "the exception rescued at line #{clause.span.start_line}"
              raise Compiler::Error, "#{clause.span.path}:#{line}: #{handled} is used after its rescue clause"
            end

            def uses_later?(node, clause)
              return reads_earlier_exception?(node, clause) if node.inside?(clause)
              return @flows.followed?(node, clause) if node.is_a?(AST::LocalVariableReadNode)
              return false if PASSING_NODES.include?(node.class) || node.is_a?(AST::VariableDefinitionNode)

              # A value of an earlier round comes to another copy only through the read of a variable.
              !@flows.in_other_copy?(node, clause) && @flows.followed?(node, clause)
            end

            def reads_earlier_exception?(node, clause)
              node.is_a?(AST::LocalVariableReadNode) &&
                ObjectReferences.reference?(node.type) && !NodeRoles.reads_exception?(node, clause) &&
                !NodeRoles.in_unused_clause?(node) && @flows.reads_earlier_round?(node, clause)
            end
          end
        end
      end
    end
  end
end

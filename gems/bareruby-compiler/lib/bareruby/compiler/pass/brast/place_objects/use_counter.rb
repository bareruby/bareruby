# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Counts how many of the given calls and literals one path through a method can evaluate. The body of a loop
          # counts once.
          # Where the paths are not told apart, the count is the larger one.
          # UseCounter stays one class because the count of every node depends on the paths that arrive at it.
          class UseCounter # rubocop:disable Metrics/ClassLength
            def initialize(uses)
              @uses = uses
              @maximum = 0
              @exits = {}.compare_by_identity
            end

            def maximum(method)
              count = 0
              [method.positional_parameters, method.keyword_parameters].each do |parameters|
                nodes(parameters).each { count = optional(it.value, count) }
              end
              chain(method.body, count)
              @maximum
            end

            private

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            # The count is nil where no path arrives.
            def chain(terminal, count)
              nodes(terminal).each { count &&= evaluate(it, count) }
              count
            end

            def optional(terminal, count) = [count, chain(terminal, count)].compact.max

            def evaluate(node, count)
              used = use(node, paths(node, count))
              # The path that goes on after the expression did not raise the exception.
              return count if node.is_a?(Compiler::ASTIR::BareRubyAST::FailureNode)

              [used, @exits.delete(node)].compact.max
            end

            def use(node, count)
              return count if count.nil? || !@uses.key?(node)

              count += @uses.fetch(node)
              @maximum = [@maximum, count].max
              count
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that leaves or joins a path
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that leaves or joins a path
            def paths(node, count)
              case node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then count
              when Compiler::ASTIR::BareRubyAST::IfNode then branches(node, [node.statements, node.subsequent], count)
              when Compiler::ASTIR::BareRubyAST::UnlessNode
                branches(node, [node.statements, node.else_clause], count)
              when Compiler::ASTIR::BareRubyAST::CaseNode then case_paths(node, count)
              when Compiler::ASTIR::BareRubyAST::AndNode, Compiler::ASTIR::BareRubyAST::OrNode
                shortened(node, :left, count)
              when Compiler::ASTIR::BareRubyAST::AndWriteNode, Compiler::ASTIR::BareRubyAST::OrWriteNode
                shortened(node, :target, count)
              when Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode,
                   Compiler::ASTIR::BareRubyAST::BlockNode, Compiler::ASTIR::BareRubyAST::LambdaNode
                node.sub_code_blocks.each_value.reduce(count) { |before, terminal| optional(terminal, before) }
              when Compiler::ASTIR::BareRubyAST::ForNode then shortened(node, :collection, count)
              when Compiler::ASTIR::BareRubyAST::BeginNode then begin_paths(node, count)
              when Compiler::ASTIR::BareRubyAST::RescueModifierNode
                completed, highest = highest_count(count) { chain(node.expression, count) }
                [completed, chain(node.rescue_expression, highest)].compact.max
              when Compiler::ASTIR::BareRubyAST::BreakNode, Compiler::ASTIR::BareRubyAST::NextNode,
                   Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::RetryNode
                leave(node, count)
              else sequence(node, count)
              end
            end

            def sequence(node, count)
              return shortened(node, :receiver, count) if safe_navigation?(node)

              node.sub_code_blocks.each_value { |terminal| count &&= chain(terminal, count) }
              count
            end

            def safe_navigation?(node)
              node in Compiler::ASTIR::BareRubyAST::CallNode[safe_navigation: true]
            end

            def branches(node, terminals, count)
              count = chain(node.predicate, count)
              terminals.filter_map { |terminal| chain(terminal, count) if count }.max
            end

            # Only the first sub code block is always evaluated.
            def shortened(node, first, count)
              count = chain(node.sub_code_blocks.fetch(first), count)
              others = node.sub_code_blocks.except(first).each_value
              others.reduce(count) { |before, terminal| before && optional(terminal, before) }
            end

            def case_paths(node, count)
              count = chain(node.predicate, count)
              return if count.nil?

              completed = nodes(node.conditions).grep(Compiler::ASTIR::BareRubyAST::WhenNode).map do |clause|
                count = optional(clause.conditions, count)
                chain(clause.statements, count)
              end
              [*completed, chain(node.else_clause, count)].compact.max
            end

            def leave(node, count)
              node.sub_code_blocks.each_value { |terminal| count &&= chain(terminal, count) }
              @exits[node.target] = [@exits[node.target], count].compact.max if count
              nil
            end

            # An exception can leave the statements at any point, so a rescue clause starts from their highest count.
            # InferTypes copies the ensure clause to every rescue clause, so a path evaluates only one of the copies.
            def begin_paths(node, count)
              completed, raised = highest_count(count) { chain(node.statements, count) }
              completed, highest = highest_count(raised) { completed && else_paths(node, completed) }
              rescued = nodes(node.rescue_clauses).map { rescue_paths(it, raised) }
              [ensured(node.ensure_clause, completed, highest), *rescued].compact.max
            end

            def else_paths(node, count)
              node.sub_code_blocks.key?(:else_clause) ? chain(node.else_clause, count) : count
            end

            def rescue_paths(node, count)
              completed, highest = highest_count(count) do
                started = chain(node.exceptions, count)
                started && chain(node.statements, started)
              end
              ensured(node.ensure_clauses, completed, highest)
            end

            # Every way out of the statements evaluates the ensure clause, break and return too.
            def ensured(terminal, completed, highest)
              clauses = nodes(terminal)
              return completed if clauses.empty?

              count = clauses.filter_map { chain(it.statements, highest) }.max
              @exits.transform_values! { [it, count].compact.max }
              completed && count
            end

            def highest_count(count)
              before = @maximum
              @maximum = count
              completed = yield
              highest = @maximum
              @maximum = [before, highest].max
              [completed, highest]
            end
          end
        end
      end
    end
  end
end

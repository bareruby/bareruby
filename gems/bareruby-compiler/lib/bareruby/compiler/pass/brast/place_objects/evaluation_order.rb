# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Tells what a method, a block, a lambda, or the program can evaluate after one of its nodes. Where a path is
          # uncertain, the order has it, so a variable can seem to be read later but never the other way around.
          # EvaluationOrder stays one class because every step links to the steps that arrive at it.
          class EvaluationOrder # rubocop:disable Metrics/ClassLength
            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one line makes each table that the steps fill
            def initialize(frame)
              @frame = frame
              @following = []
              @read = {}
              @written = {}
              @arriving = []
              @jumps = []
              @evaluated = {}.compare_by_identity
              @started = {}.compare_by_identity
              @returning = {}.compare_by_identity
              @runs = {}.compare_by_identity
              @captured = {}.compare_by_identity
              @scopes = {}.compare_by_identity
              @assigned_in_literals = {}.compare_by_identity
              step
              frame.sub_code_blocks.each_value { chain(it) }
            end

            def read_after?(node, variable) = read?(@following.fetch(@evaluated.fetch(node)), variable)

            # A loop starts at each run of its body, and a begin starts again at retry.
            def read_from_start?(node, variable) = read?([@started.fetch(node)], variable)

            # Any call can run a block or a lambda that assigns the variable.
            def assigned_in_literal?(variable) = @assigned_in_literals.key?(variable)

            # A variable that something can read once the run of a loop or of the statements of a begin is over.
            def read_after_run?(node, variable)
              read?(@runs.fetch(node).flat_map { steps_after(it, @started.fetch(node)) }, variable)
            end

            # Whether a run of a loop or of the statements of a begin can come after the node.
            def runs_after?(loop_node, node)
              later = steps_from(@following.fetch(@evaluated.fetch(node)))
              @runs.fetch(loop_node).any? { |run| run.any? { later.key?(it) } }
            end

            # A loop that every run leaves and a begin without retry never start again.
            def starts_again?(node) = @returning.fetch(node).any? { reachable_steps.key?(it) }

            private

            def read?(steps, variable)
              return in_scope?(steps, variable) if @captured.key?(variable) || !inside?(variable)

              visited = {}
              until steps.empty?
                current, *steps = steps
                next if visited.key?(current)

                visited[current] = true
                return true if @read[current].equal?(variable)

                steps += @following.fetch(current) unless @written[current].equal?(variable)
              end
              false
            end

            # A block or a lambda can run at any time, so a variable that it reads can be read at every step of the
            # scope of the variable. What keeps the block or the lambda after the scope has a variable of its own. A
            # variable outside the frame and a captured variable of the whole frame have no scope here.
            def in_scope?(steps, variable)
              scope = @scopes[variable]
              scope.nil? || steps.any? { scope.cover?(it) }
            end

            def inside?(variable)
              node = variable
              node = node.parent until node.nil? || node.equal?(@frame)
              !node.nil?
            end

            def steps_after(run, start)
              following = run.select { reachable_steps.key?(it) }.flat_map { @following.fetch(it) }
              following.select { it == start || !run.cover?(it) }
            end

            def reachable_steps = @reachable_steps ||= steps_from([0])

            def steps_from(steps)
              visited = {}
              until steps.empty?
                current, *steps = steps
                next if visited.key?(current)

                visited[current] = true
                steps += @following.fetch(current)
              end
              visited
            end

            def step
              added = @following.size
              @following << []
              @arriving.each { @following.fetch(it) << added }
              @arriving = [added]
              added
            end

            def nodes(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def chain(terminal) = nodes(terminal).each { evaluate(it) }

            def evaluate(node)
              case node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode then nil
              when Compiler::ASTIR::BareRubyAST::BlockNode, Compiler::ASTIR::BareRubyAST::LambdaNode then capture(node)
              else paths(node)
              end
              @arriving += jumps_to(node, :leave)
              @evaluated[node] = step
            end

            def capture(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode,
                   Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode
                @captured[node.variable] = true
                assigned = node.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)
                @assigned_in_literals[node.variable] = true if assigned
              end
              node.sub_code_blocks.each_value { |terminal| nodes(terminal).each { capture(it) } }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that leaves or joins a path
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that leaves or joins a path
            def paths(node)
              case node
              when Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then @read[step] = node.variable
              when Compiler::ASTIR::BareRubyAST::WriteNode then assign(node)
              when Compiler::ASTIR::BareRubyAST::OrWriteNode, Compiler::ASTIR::BareRubyAST::AndWriteNode
                target = node.target.after
                @read[step] = target.variable if target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)
                branches([node]) { assign(it) }
              when Compiler::ASTIR::BareRubyAST::IfNode
                chain(node.predicate)
                branches([node.statements, node.subsequent], skipped: false) { chain(it) }
              when Compiler::ASTIR::BareRubyAST::UnlessNode
                chain(node.predicate)
                branches([node.statements, node.else_clause], skipped: false) { chain(it) }
              when Compiler::ASTIR::BareRubyAST::CaseNode then case_paths(node)
              when Compiler::ASTIR::BareRubyAST::AndNode, Compiler::ASTIR::BareRubyAST::OrNode
                chain(node.left)
                branches([node.right]) { chain(it) }
              when Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode
                loop_paths(node)
              when Compiler::ASTIR::BareRubyAST::ForNode then for_paths(node)
              when Compiler::ASTIR::BareRubyAST::BeginNode then begin_paths(node)
              when Compiler::ASTIR::BareRubyAST::StatementsNode then statements_paths(node)
              when Compiler::ASTIR::BareRubyAST::RescueModifierNode
                interrupted = interrupted_steps { chain(node.expression) }
                branches([node.rescue_expression], from: interrupted) { chain(it) }
              when Compiler::ASTIR::BareRubyAST::BreakNode, Compiler::ASTIR::BareRubyAST::NextNode,
                   Compiler::ASTIR::BareRubyAST::ReturnNode, Compiler::ASTIR::BareRubyAST::RetryNode
                jump(node)
              else sequence(node)
              end
            end

            def assign(node)
              chain(node.value)
              chain(node.failures)
              target = node.target.after
              return chain(node.target) unless target.is_a?(Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode)

              @written[step] = target.variable
            end

            def sequence(node)
              terminals = node.sub_code_blocks.values
              return terminals.each { chain(it) } unless safe_navigation?(node)

              receiver, *others = terminals
              chain(receiver)
              branches([others]) { |skipped| skipped.each { chain(it) } }
            end

            def safe_navigation?(node)
              node in Compiler::ASTIR::BareRubyAST::CallNode[safe_navigation: true]
            end

            # Evaluates only one of the branches, or none of them when the node can skip them.
            def branches(branches, from: @arriving, skipped: true)
              completed = skipped ? @arriving : []
              branches.each do |branch|
                @arriving = from
                yield branch
                completed += @arriving
              end
              @arriving = completed
            end

            def case_paths(node)
              chain(node.predicate)
              completed = nodes(node.conditions).grep(Compiler::ASTIR::BareRubyAST::WhenNode).flat_map { clause_end(it) }
              chain(node.else_clause)
              @arriving += completed
            end

            # Goes on to the next clause, and gives the steps that leave the case after the statements of this one.
            def clause_end(clause)
              chain(clause.conditions)
              condition = @arriving
              chain(clause.statements)
              completed = @arriving
              @arriving = condition
              completed
            end

            def loop_paths(node)
              @started[node] = step
              loop_body(node) if node.begin_modifier
              chain(node.predicate)
              completed = @arriving
              loop_body(node) unless node.begin_modifier
              @runs[node] = [@started.fetch(node)...@following.size]
              start_again(node, @arriving)
              @arriving = completed
            end

            def for_paths(node)
              chain(node.collection)
              @started[node] = step
              completed = @arriving
              @written[step] = node.variable
              loop_body(node)
              @runs[node] = [@started.fetch(node)...@following.size]
              start_again(node, @arriving)
              @arriving = completed
            end

            def loop_body(node)
              chain(node.statements)
              @arriving += jumps_to(node, :next)
            end

            def start_again(node, steps)
              @returning[node] = steps
              steps.each { @following.fetch(it) << @started.fetch(node) }
            end

            # Every run of the statements of an expanded call makes the environment of its own variables.
            def statements_paths(node)
              nodes(node.body).each do |statement|
                evaluate(statement)
                start_scopes(statement.variables) if statement.is_a?(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
              end
              environments = nodes(node.body).grep(Compiler::ASTIR::BareRubyAST::EnvironmentNode)
              end_scopes(environments.flat_map(&:variables))
            end

            def start_scopes(variables) = variables.each { @scopes[it] = (@following.size..) }

            def end_scopes(variables)
              variables.each { @scopes[it] = @scopes.fetch(it).begin...@following.size }
            end

            # An exception can leave the statements at any step.
            def interrupted_steps
              before = @arriving
              first = @following.size
              yield
              before + (first...@following.size).to_a
            end

            def begin_paths(node)
              @started[node] = step
              jumps = @jumps.size
              steps = interrupted_steps { rescued_paths(node) }
              ensure_paths(nodes(node.ensure_clause), steps, jumps)
              start_again(node, jumps_to(node, :retry))
            end

            def rescued_paths(node)
              raised = interrupted_steps { chain(node.statements) }
              @runs[node] = [@started.fetch(node)...@following.size]
              chain(node.else_clause) if node.else_clause
              branches(nodes(node.rescue_clauses), from: raised) { rescue_run(node, it) }
            end

            def rescue_run(node, clause)
              first = @following.size
              rescue_paths(clause)
              @runs[node] << (first...@following.size)
            end

            def rescue_paths(clause)
              jumps = @jumps.size
              steps = interrupted_steps do
                chain(clause.exceptions)
                take_exception(clause.variable) if clause.variable
                chain(clause.statements)
              end
              ensure_paths(nodes(clause.ensure_clauses), steps, jumps)
              end_scopes([clause.variable]) if clause.variable
            end

            def take_exception(variable)
              @written[step] = variable
              start_scopes([variable])
            end

            # Every way out of the statements evaluates one of the clauses and goes on where it would go without them.
            def ensure_paths(clauses, steps, jumps)
              return if clauses.empty?

              left = @jumps.drop(jumps)
              branches(clauses, from: steps) { chain(it.statements) }
              @jumps.concat(left.map { |target, kind, _| [target, kind, @arriving] })
            end

            def jump(node)
              node.sub_code_blocks.each_value { chain(it) }
              @jumps << [node.target, jump_kind(node), @arriving]
              @arriving = []
            end

            def jump_kind(node)
              return :retry if node.is_a?(Compiler::ASTIR::BareRubyAST::RetryNode)

              repeated = node.is_a?(Compiler::ASTIR::BareRubyAST::NextNode) && loop?(node.target)
              repeated ? :next : :leave
            end

            def loop?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::WhileNode, Compiler::ASTIR::BareRubyAST::UntilNode,
                   Compiler::ASTIR::BareRubyAST::ForNode
                true
              else false
              end
            end

            def jumps_to(node, kind)
              arriving = @jumps.select { |target, jump, _| target.equal?(node) && jump == kind }
              arriving.flat_map(&:last)
            end
          end
        end
      end
    end
  end
end

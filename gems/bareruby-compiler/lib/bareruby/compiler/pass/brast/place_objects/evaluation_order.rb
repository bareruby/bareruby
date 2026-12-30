# frozen_string_literal: true

require_relative "../../../pass"
require_relative "node_roles"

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
              @preceding = []
              @read = Hash.new { |steps, variable| steps[variable] = [] }.compare_by_identity
              @before_reads = {}.compare_by_identity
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

            # Whether the read can give the value of one of the assignments, because a path goes from the assignment to
            # the read without another assignment of the variable.
            def reads_value_of?(read, assignments)
              variable = read.variable
              return true if @captured.key?(variable) || !variable.inside?(@frame)

              steps = steps_before([@evaluated.fetch(read)], variable)
              assignments.any? { steps.key?(@evaluated.fetch(it)) }
            end

            # A loop that every run leaves and a begin without retry never start again.
            def starts_again?(node) = @returning.fetch(node).any? { reachable_steps.key?(it) }

            private

            def read?(steps, variable)
              return in_scope?(steps, variable) if @captured.key?(variable) || !variable.inside?(@frame)

              before_reads = @before_reads[variable] ||= steps_before(@read.fetch(variable, []), variable)
              steps.any? { before_reads.key?(it) }
            end

            # The steps from which a path arrives at one of the given steps before it writes the variable. One walk back
            # from the reads answers for every node. A walk forward from each node would visit the same steps again for
            # each node.
            def steps_before(steps, variable)
              visited = {}
              until steps.empty?
                steps.each { visited[it] = true }
                preceding = steps.flat_map { @preceding.fetch(it) }.uniq
                steps = preceding.reject { visited.key?(it) || @written[it].equal?(variable) }
              end
              visited
            end

            # A block or a lambda can run at any time, so a variable that it reads can be read at every step of the
            # scope of the variable. What keeps the block or the lambda after the scope has a variable of its own. A
            # variable outside the frame and a captured variable of the whole frame have no scope here.
            def in_scope?(steps, variable)
              scope = @scopes[variable]
              scope.nil? || steps.any? { scope.cover?(it) }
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
              @preceding << @arriving
              @arriving.each { @following.fetch(it) << added }
              @arriving = [added]
              added
            end

            def chain(terminal) = terminal.each { evaluate(it) }

            def evaluate(node)
              case node
              when AST::MethodDefinitionNode then nil
              when AST::BlockNode, AST::LambdaNode then capture(node) unless NodeRoles.in_unused_clause?(node)
              else paths(node)
              end
              @arriving += jumps_to(node, :leave)
              @evaluated[node] = step
            end

            def capture(node)
              case node
              when AST::LocalVariableReadNode, AST::LocalVariableTargetNode
                @captured[node.variable] = true
                assigned = node.is_a?(AST::LocalVariableTargetNode)
                @assigned_in_literals[node.variable] = true if assigned
              end
              node.sub_code_blocks.each_value { |terminal| terminal.each { capture(it) } }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every node that leaves or joins a path
            # rubocop:disable-next Metrics/MethodLength -- one case covers every node that leaves or joins a path
            def paths(node)
              case node
              when AST::LocalVariableReadNode then @read[node.variable] << step
              when AST::WriteNode then assign(node)
              # A call that gives an argument skips the default value of the parameter.
              when AST::ParameterNode then branches([node.value]) { chain(it) }
              when AST::OrWriteNode, AST::AndWriteNode
                target = node.target.after
                @read[target.variable] << step if target.is_a?(AST::LocalVariableTargetNode)
                branches([node]) { assign(it) }
              when AST::IfNode
                chain(node.predicate)
                branches([node.statements, node.subsequent], skipped: false) { chain(it) }
              when AST::UnlessNode
                chain(node.predicate)
                branches([node.statements, node.else_clause], skipped: false) { chain(it) }
              when AST::CaseNode then case_paths(node)
              when AST::AndNode, AST::OrNode
                chain(node.left)
                branches([node.right]) { chain(it) }
              when AST::WhileNode, AST::UntilNode
                loop_paths(node)
              when AST::ForNode then for_paths(node)
              when AST::BeginNode then begin_paths(node)
              when AST::StatementsNode then statements_paths(node)
              when AST::RescueModifierNode
                interrupted = interrupted_steps { chain(node.expression) }
                branches([node.rescue_expression], from: interrupted) { chain(it) }
              when AST::BreakNode, AST::NextNode, AST::ReturnNode, AST::RetryNode
                jump(node)
              else sequence(node)
              end
            end

            def assign(node)
              chain(node.value)
              chain(node.failures)
              target = node.target.after
              return chain(node.target) unless target.is_a?(AST::LocalVariableTargetNode)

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
              node in AST::CallNode[safe_navigation: true]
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
              completed = node.conditions.grep(AST::WhenNode).flat_map { clause_end(it) }
              chain(node.else_clause)
              @arriving += completed
            end

            # Goes on to the next clause, and gives the steps that leave the case after the statements of this one. The
            # case evaluates no condition after the one that matches.
            def clause_end(clause)
              matched = clause.conditions.flat_map do |condition|
                evaluate(condition)
                @arriving
              end
              conditions = @arriving
              @arriving = matched
              chain(clause.statements)
              completed = @arriving
              @arriving = conditions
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
              @preceding[@started.fetch(node)] += steps
            end

            # Every run of the statements of an expanded call makes the environment of its own variables.
            def statements_paths(node)
              node.body.each do |statement|
                evaluate(statement)
                start_scopes(statement.variables) if statement.is_a?(AST::EnvironmentNode)
              end
              environments = node.body.grep(AST::EnvironmentNode)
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
              ensure_paths(node.ensure_clause.to_a, steps, jumps)
              start_again(node, jumps_to(node, :retry))
            end

            # Nothing arrives at a clause that no exception reaches, so what it reads and assigns changes no path.
            def rescued_paths(node)
              raised = interrupted_steps { chain(node.statements) }
              @runs[node] = [@started.fetch(node)...@following.size]
              chain(node.else_clause) if node.else_clause
              taking, unused = node.rescue_clauses.partition(&:exception_class)
              branches(taking, from: raised) { rescue_run(node, it) }
              branches(unused, from: []) { rescue_run(node, it) }
            end

            def rescue_run(node, clause)
              first = @following.size
              rescue_paths(clause)
              @runs[node] << (first...@following.size)
            end

            def rescue_paths(clause)
              jumps = @jumps.size
              steps = interrupted_steps do
                # CreateCppSource takes the classes from the types and never evaluates the expressions.
                branches([clause.exceptions]) { chain(it) }
                take_exception(clause.variable) if clause.variable
                chain(clause.statements)
              end
              ensure_paths(clause.ensure_clauses.to_a, steps, jumps)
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
              return :retry if node.is_a?(AST::RetryNode)

              repeated = node.is_a?(AST::NextNode) && loop?(node.target)
              repeated ? :next : :leave
            end

            def loop?(node)
              case node
              when AST::WhileNode, AST::UntilNode, AST::ForNode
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

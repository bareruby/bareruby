# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          # TypeInferrer stays one class instead of one per kind of node, so it grows with each kind of node it infers.
          class TypeInferrer # rubocop:disable Metrics/ClassLength
            INT_WIDTH = 32
            INT_NAMES = { Int: :"Int#{INT_WIDTH}", Byte: :UInt8, Int?: :"Int#{INT_WIDTH}?", Byte?: :UInt8? }.freeze
            LITERALS = [
              Compiler::ASTIR::BareRubyAST::IntegerNode, Compiler::ASTIR::BareRubyAST::FloatNode,
              Compiler::ASTIR::BareRubyAST::SymbolNode, Compiler::ASTIR::BareRubyAST::TrueNode,
              Compiler::ASTIR::BareRubyAST::FalseNode, Compiler::ASTIR::BareRubyAST::NilNode
            ].freeze
            Completion = Data.define(:kind, :source, :target, :type, :table,
                                     :exception_class, :exception_origin, :handled)

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method starts every table the inference keeps across the rounds and the loops
            def initialize(root, definitions)
              @root = root
              @definitions = definitions
              @changed = false
              @inferred = {}.compare_by_identity
              @instances = {}.compare_by_identity
              @templates = {}.compare_by_identity
              @current_types = {}.compare_by_identity
              @loop_tables = {}.compare_by_identity
              @subject_types = {}.compare_by_identity
              @constant_types = {}
              @storage_types = {}
              @class_variable_types = {}
              @block_keys = {}.compare_by_identity
              @proc_literals = []
              @proc_numbers = {}.compare_by_identity
              @invocations = {}.compare_by_identity
              @block_types = {}.compare_by_identity
              @passed_procs = Hash.new { |procs, method_definition| procs[method_definition] = [] }.compare_by_identity
              @rewritten = {}.compare_by_identity
              @deferred_blocks = []
              @mismatched_callees = []
              @instance_keys = {}.compare_by_identity
              @array_sites = {}
              @array_spans = []
              @array_element_types = {}
              @raised = {}.compare_by_identity
              @failures = {}
              @failing_nodes = {}.compare_by_identity
              @failed_classes = []
              @completions = []
              @ensure_templates = {}.compare_by_identity
              @ensure_copies = {}.compare_by_identity
              @rescue_templates = {}.compare_by_identity
              @rescue_copies = {}.compare_by_identity
              @handled = []
              @transfers = { summaries: {}.compare_by_identity, origins: {}.compare_by_identity,
                             blocks: {}.compare_by_identity }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop infers every program again until no type changes
            def infer
              resolve_native_types
              collect_native_raises
              separate_rescue_variables
              loop do
                @changed = false
                @inferred = {}.compare_by_identity
                @mismatched_callees.clear
                @transfers.fetch(:origins).clear
                @failed_classes.clear
                @failing_nodes.clear
                program = @root.programs.after
                until program.terminal?
                  infer_program(program)
                  program = program.after
                end
                infer_failures
                finalize_types unless @changed
                break unless @changed
              end
              place_failures
              remove_unused_instances
              redirect_mismatched_callees
            end

            private

            # The C++ source of a class defines the function of every row, so a row that another definition replaced
            # takes its types too.
            def resolve_native_types
              native_rows(@root).each do |row|
                classes = lexical_classes(row)
                variable = row.body.after.variables.after
                until variable.terminal?
                  variable.type = native_type(variable.type, classes)
                  variable = variable.after
                end
              end
              nil
            end

            def native_rows(node)
              return [node] if node in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode[kind: :native_def]

              rows = []
              node.sub_code_blocks.each_value do |terminal_node|
                child = terminal_node.after
                until child.terminal?
                  rows.concat(native_rows(child))
                  child = child.after
                end
              end
              rows
            end

            def native_type(type, classes)
              case type
              in :Int | :Int? | :Byte | :Byte? then INT_NAMES.fetch(type)
              in nil | :nil | :Bool | :Float | :Float? | /\AU?Int\d+\??\z/ then type
              else class_named(type, classes) || type
              end
            end

            # A path that starts with :: has an empty first name and starts at Object.
            def class_named(path, classes)
              first, *names = path.to_s.split("::").map(&:to_sym)
              owners = [*classes, *ancestors(classes.first || :Object), *ancestors(:Object)]
              found = first == :"" ? :Object : class_constant(owners, first)
              names.reduce(found) do |owner, name|
                class_constant(owner == :Object ? ancestors(owner) : ancestors(owner) - ancestors(:Object), name)
              end
            end

            def class_constant(owners, name) = owners.filter_map { @definitions.dig(it, :constants, name) }.first

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- resolve each row before recording the exception provenance
            def collect_native_raises
              rows = @definitions.values.flat_map { it[:methods].values.flatten }.select { it.kind == :native_def }
              rows.each do |row|
                @raised[row] = []
                constant = row.raises.after
                until constant.terminal?
                  exception_class = infer_node(constant).to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
                  @raised[row] << [exception_class, :unknown]
                  constant = constant.after
                end
              end
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method moves the definition of every exception variable into the rescue clauses that receive it
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method moves the definition of every exception variable into the rescue clauses that receive it
            def separate_rescue_variables
              nodes = []
              pending = [@root]
              until pending.empty?
                node = pending.pop
                nodes << node
                if node.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode)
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
              variables = nodes.grep(Compiler::ASTIR::BareRubyAST::RescueNode).filter_map(&:variable).uniq
              variables.each do |variable|
                references = nodes.select { |node| node.deconstruct_keys(nil).values.any? { it.equal?(variable) } }
                clauses = {}.compare_by_identity
                outside = []
                references.each do |reference|
                  clause = reference
                  until clause.nil? ||
                        (clause.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) && clause.variable.equal?(variable))
                    clause = clause.parent
                  end
                  clause ? (clauses[clause] ||= []) << reference : outside << reference
                end
                direct = clauses.keys.map(&:parent).uniq
                next unless outside.all? { |reference| direct.any? { inside?(reference, it.ensure_clause.after) } }

                clauses.each do |clause, clause_references|
                  definition = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: variable.span,
                                                                                        name: variable.name)
                  clause.variables.insert_before(definition)
                  copies = {}.compare_by_identity
                  copies[variable] = definition
                  clause_references.each { it.redirect_references(copies) }
                end
                variable.delete if outside.empty?
              end
              separate_clause_variables(nodes)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method moves every local variable that each of its rescue clauses uses up into those clauses
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method moves every local variable that each of its rescue clauses uses up into those clauses
            def separate_clause_variables(nodes)
              references = {}.compare_by_identity
              nodes.each do |node|
                variables = node.deconstruct_keys(nil).values.grep(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
                variables.each { (references[it] ||= []) << node }
              end
              retry_targets = nodes.grep(Compiler::ASTIR::BareRubyAST::RetryNode).map(&:target)
              cleanup_bodies = nodes.grep(Compiler::ASTIR::BareRubyAST::BeginNode).reject do |body|
                retry_targets.include?(body) ||
                  body.rescue_clauses.after.terminal? || body.ensure_clause.after.terminal?
              end
              nodes.grep(Compiler::ASTIR::BareRubyAST::ScopeNode).each do |scope|
                variable = scope.variables.after
                until variable.terminal?
                  following = variable.after
                  refs = references.fetch(variable, [])
                  fallback, specialized = refs.partition do |reference|
                    cleanup_bodies.any? { |body| inside?(reference, body.ensure_clause.after) }
                  end
                  targets = clause_targets(variable, specialized)
                  fallback_covered = fallback.all? do |reference|
                    targets&.keys&.any? { inside?(reference, it.parent.ensure_clause.after) }
                  end
                  if fallback_covered && targets&.keys&.all? { assigned_before_reads?(variable, it) }
                    targets.each do |clause, clause_references|
                      definition = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: variable.span,
                                                                                            name: variable.name)
                      clause.variables.insert_before(definition)
                      copies = {}.compare_by_identity
                      copies[variable] = definition
                      clause_references.each { it.redirect_references(copies) }
                    end
                    variable.delete if fallback.empty?
                  end
                  variable = following
                end
              end
              nil
            end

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
                  in_block ||= parent.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode) ||
                               parent.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)
                  if parent.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) &&
                     %i[statements ensure_clauses].include?(node.sub_code_block_name)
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

            def assigned_before_reads?(variable, clause)
              catch(:read_before_write) do
                assignment_state(clause.statements, variable, false)
                true
              end
            end

            def assignment_state(terminal, variable, state)
              node = terminal.after
              until node.terminal?
                state = assignment_node_state(node, variable, state)
                node = node.after
              end
              state
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of node that decides whether a variable is assigned before it is read
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of node that decides whether a variable is assigned before it is read
            def assignment_node_state(node, variable, state)
              case node
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode if node.variable.equal?(variable)
                throw :read_before_write, false if state == false
                state
              in Compiler::ASTIR::BareRubyAST::WriteNode[target:] if target.after in { variable: ^variable }
                assignment_state(node.value, variable, state) == :never ? :never : true
              in Compiler::ASTIR::BareRubyAST::IfNode
                predicate_state = assignment_state(node.predicate, variable, state)
                join_assignment_states([assignment_state(node.statements, variable, predicate_state),
                                        assignment_state(node.subsequent, variable, predicate_state)])
              in Compiler::ASTIR::BareRubyAST::AndNode | Compiler::ASTIR::BareRubyAST::OrNode
                left_state = assignment_state(node.left, variable, state)
                assignment_state(node.right, variable, left_state)
                left_state
              in Compiler::ASTIR::BareRubyAST::CaseNode
                predicate_state = assignment_state(node.predicate, variable, state)
                states = []
                when_node = node.conditions.after
                until when_node.terminal?
                  assignment_state(when_node.conditions, variable, predicate_state)
                  states << assignment_state(when_node.statements, variable, predicate_state)
                  when_node = when_node.after
                end
                join_assignment_states([*states, assignment_state(node.else_clause, variable, predicate_state)])
              in Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode
                if node.begin_modifier
                  assignment_state(node.predicate, variable, assignment_state(node.statements, variable, state))
                  state
                else
                  predicate_state = assignment_state(node.predicate, variable, state)
                  assignment_state(node.statements, variable, predicate_state)
                  predicate_state
                end
              in Compiler::ASTIR::BareRubyAST::BeginNode
                body_state = assignment_state(node.statements, variable, state)
                states = [node.else_clause ? assignment_state(node.else_clause, variable, body_state) : body_state]
                clause = node.rescue_clauses.after
                until clause.terminal?
                  assignment_state(clause.exceptions, variable, state)
                  states << assignment_state(clause.statements, variable, state)
                  clause = clause.after
                end
                joined = join_assignment_states(states)
                ensure_state = assignment_state(node.ensure_clause, variable, state)
                [joined, ensure_state].include?(:never) ? :never : joined || ensure_state
              in Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode |
                 Compiler::ASTIR::BareRubyAST::ReturnNode
                assignment_state(node.value, variable, state)
                :never
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode
                assignment_state(node.arguments, variable, state)
                :never
              in Compiler::ASTIR::BareRubyAST::RetryNode then :never
              in Compiler::ASTIR::BareRubyAST::CallNode if node.safe_navigation
                receiver_state = assignment_state(node.receiver, variable, state)
                %i[arguments block nil_argument_paths].each do |name|
                  assignment_state(node.sub_code_blocks[name], variable, receiver_state)
                end
                receiver_state
              else
                node.sub_code_blocks.each_value.reduce(state) do |current, terminal|
                  assignment_state(terminal, variable, current)
                end
              end
            end

            def join_assignment_states(states)
              ending = states.reject { it == :never }
              ending.empty? ? :never : ending.all?
            end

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

            def infer_program(program)
              scope = program.scope.after
              collect_completions { with_current_types([scope.variables.after]) { infer_statements(scope.body) } }
              @handled = []
              nil
            end

            # The name of a Proc type merges the types of its literals. A name written during the walk would be merged
            # with a type that is not rewritten yet. A merge that makes two Array types share their elements changes
            # types that the inference has already used, so the inference runs again before any name is written.
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one loop walks every node of the tree and rewrites the Proc and Array types in its type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one loop walks every node of the tree and rewrites the Proc and Array types in its type
            def finalize_types
              copies = [@instances, @rescue_copies, @ensure_copies].flat_map(&:values).flat_map(&:values)
              unused = copies.reject { @inferred.key?(it) }.to_h { [it, true] }.compare_by_identity
              type_names = {}.compare_by_identity
              nodes = [@root]
              until nodes.empty?
                node = nodes.pop
                next if unused.key?(node)

                type_names[node] = final_type_name(node.type) if node.respond_to?(:type=)
                node.ancestors = ancestors(opened_class(node)) if node.is_a?(Compiler::ASTIR::BareRubyAST::ClassNode)
                node.sub_code_blocks.each_value do |terminal_node|
                  child = terminal_node.after
                  until child.terminal?
                    nodes << child
                    child = child.after
                  end
                end
              end
              type_names.each { |node, type_name| node.type = type_name } unless @changed
              nil
            end

            def opened_class(class_node)
              self_type = class_node.body.after.variables.after.type
              self_type.to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method writes the element of an Array type and the parameters and the return value of a Proc type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method writes the element of an Array type and the parameters and the return value of a Proc type
            def final_type_name(type_name, visiting = [])
              return type_name unless proc_type?(type_name) || array_type?(type_name)

              base = non_nil_type(type_name)
              raise Compiler::Error, "a type includes itself: #{base}" if visiting.include?(base)

              # An undecided part does not leave the whole type undecided, because a program can keep and test a Proc
              # that no call runs and the variables that it assigns. No value of that part exists, like the elements
              # of an empty array.
              if array_type?(base)
                element_name = final_type_name(array_element_type(base), [*visiting, base]) || :never
                return :"Array[#{element_name}]#{"?" if type_name.end_with?("?")}"
              end

              parameter_types, keyword_types, return_type = proc_parts(base)
              names = [*parameter_types, return_type].map { final_type_name(it, [*visiting, base]) || :never }
              keywords = keyword_types.map { |name, type| [name, final_type_name(type, [*visiting, base]) || :never] }

              *parameter_names, return_name = names
              parameters = [*parameter_names, *keywords.map { |name, type| "#{name}: #{type}" }]
              :"Proc[(#{parameters.join(", ")}) -> #{return_name}]#{"?" if type_name.end_with?("?")}"
            end

            def proc_type(block)
              number = @proc_numbers[block] ||= (@proc_literals << block).size - 1
              :"Proc{#{number}}"
            end

            def proc_type?(type_name) = type_name&.start_with?("Proc{")

            def array_type(array)
              method_definition = array.parent
              until method_definition.nil? || method_definition.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                method_definition = method_definition.parent
              end
              site = [array.span, site_key(@instance_keys[method_definition])]
              number = @array_sites[site] ||= (@array_spans << array.span).size - 1
              @array_element_types[number] ||= { numbers: [number], type: nil }
              :"Array{#{number}}"
            end

            def site_key(key)
              case key
              in [:Array, [Integer, *] => numbers]
                [:Array, numbers.map { @array_spans[it] }.uniq.sort_by { [it.path, it.start_offset] }]
              in Array then key.map { site_key(it) }
              else key
              end
            end

            def array_type?(type_name) = type_name&.start_with?("Array{")

            def array_numbers(type_name) = type_name.to_s[/\{(.*)\}/, 1].split(",").map(&:to_i)

            def array_element_type(type_name) = @array_element_types[array_numbers(type_name).first][:type]

            def widen_array_elements(type_name, element_type)
              entry = @array_element_types[array_numbers(type_name).first]
              type = least_upper_bound(entry[:type], element_type)
              return if type.nil? || type == entry[:type]

              entry[:type] = type
              @changed = true
              nil
            end

            def share_array_element_types(type_name)
              entries = array_numbers(type_name).map { @array_element_types[it] }.uniq
              return if entries.size == 1

              type = entries.map { it[:type] }.reduce { |left, right| least_upper_bound(left, right) }
              shared = { numbers: entries.flat_map { it[:numbers] }, type: }
              shared[:numbers].each { @array_element_types[it] = shared }
              @changed = true
              nil
            end

            def infer_array(array)
              type = array_type(array)
              element = array.elements.after
              widen_array_elements(type, :never) if element.terminal?
              until element.terminal?
                element_type = infer_node(element)
                widen_array_elements(type, element_type == :never ? :nil : element_type)
                element = element.after
              end
              type
            end

            def infer_range(range)
              ends = [infer_statements(range.left), infer_statements(range.right)]
              raise_failures([:ArgumentError], source: range) if unordered_ends?(range, ends)
              :"Range[#{ends.map { it == :never ? :nil : it }.join(", ")}]" unless ends.include?(nil)
            end

            # A Float that is not a number has no order with the other end. A literal is always a number.
            def unordered_ends?(range, ends)
              return false if ends.intersect?([nil, :nil, :never])

              [range.left, range.right].zip(ends).any? do |terminal, type|
                non_nil_type(type) == :Float && !terminal.before.is_a?(Compiler::ASTIR::BareRubyAST::FloatNode)
              end
            end

            def proc_members(type_name)
              type_name.to_s[/\{(.*)\}/, 1].split(",").map { @proc_literals[it.to_i] }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method merges the positional and keyword parameters and the return values of every literal of a Proc type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method merges the positional and keyword parameters and the return values of every literal of a Proc type
            def proc_parts(type_name)
              members = proc_members(type_name)
              lists = members.map do |literal|
                types = []
                parameter = literal.positional_parameters.after
                until parameter.terminal?
                  types << parameter.variable.type
                  parameter = parameter.after
                end
                types
              end
              keyword_lists = []
              members.each do |literal|
                types = {}
                parameter = literal.keyword_parameters.after
                until parameter.terminal?
                  types[parameter.variable.name] = parameter.variable.type
                  parameter = parameter.after
                end
                keyword_lists << types
              end
              sizes = lists.map(&:size).uniq
              if sizes.size > 1
                raise Compiler::Error, "no least upper bound of Procs with #{sizes.join(" and ")} parameters"
              end

              keyword_names = keyword_lists.map { it.keys.sort }.uniq
              if keyword_names.size > 1
                names = keyword_names.map { "(#{it.join(", ")})" }
                raise Compiler::Error, "no least upper bound of Procs with keywords #{names.join(" and ")}"
              end

              parameter_types = lists.transpose.map do |types|
                types.reduce { |left, right| least_upper_bound(left, right) }
              end
              keyword_types = keyword_names.first.map do |name|
                [name, keyword_lists.map { it[name] }.reduce { |left, right| least_upper_bound(left, right) }]
              end
              return_types = members.map { it.return_variable.type }
              [parameter_types, keyword_types, return_types.reduce { |left, right| least_upper_bound(left, right) }]
            end

            def proc_signature(type_name, visiting = [])
              return [:Array, array_numbers(type_name)] if array_type?(type_name)
              return type_name unless proc_type?(type_name)

              base = non_nil_type(type_name)
              raise Compiler::Error, "a Proc type includes itself: #{base}" if visiting.include?(base)

              parameter_types, keyword_types, return_type = proc_parts(base)
              [:Proc, parameter_types.map { proc_signature(it, [*visiting, base]) },
               keyword_types.map { |name, type| [name, proc_signature(type, [*visiting, base])] },
               proc_signature(return_type, [*visiting, base])]
            end

            def callees(members) = members.sort_by { [it.span.path, it.span.start_offset] }

            def proc_origins(type_name)
              [:Proc, proc_members(non_nil_type(type_name)).map(&:span).uniq.sort_by { [it.path, it.start_offset] }]
            end

            def lambda_literal?(literal)
              return true if literal.is_a?(Compiler::ASTIR::BareRubyAST::LambdaNode)

              call = literal.parent
              (call in Compiler::ASTIR::BareRubyAST::CallNode | Compiler::ASTIR::BareRubyAST::SuperNode) &&
                (call.callee in { kind: :builtin_def, name: :lambda })
            end

            def accepts?(node, count)
              return true unless node.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) || lambda_literal?(node)

              parameters = []
              parameter = node.positional_parameters.after
              until parameter.terminal?
                parameters << parameter
                parameter = parameter.after
              end
              required_count = parameters.count { it.value.after.terminal? }
              (required_count..(parameters.size unless node in { forwarding: true })).cover?(count)
            end

            # rubocop:disable-next Metrics/AbcSize -- one method checks the number of the positional arguments and then the names of the keyword arguments
            def accepts_arguments?(node, names)
              return false unless accepts?(node, names.count(nil))
              return true if node in { forwarding: true }

              keywords = []
              parameter = node.keyword_parameters.after
              until parameter.terminal?
                keywords << parameter
                parameter = parameter.after
              end
              required_names = keywords.filter_map { it.variable.name if it.value.after.terminal? }
              (names.compact - keywords.map { it.variable.name }).empty? && (required_names - names).empty?
            end

            def invoked_type(members, arguments)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              return :never if accepted.empty?

              type = accepted.map { it.return_variable.type }.reduce { |left, right| least_upper_bound(left, right) }
              if type.nil?
                waiting = Completion.new(kind: :pending, source: nil, target: nil, type: nil,
                                         table: nil, exception_class: nil, exception_origin: nil, handled: nil)
                route_completion(waiting)
              end
              type
            end

            def record_transfers(owner, completions)
              transfers = completions.map do |completion|
                visible = completion.table.reject { |variable, _| inside?(variable, owner) }
                [completion.with(table: visible), @transfers.fetch(:origins).fetch(completion, [])]
              end.uniq
              summaries = @transfers.fetch(:summaries)
              return if summaries.fetch(owner, []) == transfers

              summaries[owner] = transfers
              @changed = true
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- a shared yield summary must be filtered at the call that supplied the block
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- retain the origin across forwarding and cleanup
            def propagate_transfers(call, owner)
              ast = Compiler::ASTIR::BareRubyAST
              @transfers.fetch(:summaries).fetch(owner, []).each do |completion, origins|
                # Keep the yielding method shared while selecting the paths of the supplied literal.
                bindings, remaining = origins.partition { |method, _| method.equal?(owner) }
                blocks = @transfers.fetch(:blocks).fetch(call, [])
                next unless bindings.all? { |_, block| blocks.include?(block) }

                if call.is_a?(ast::YieldNode) || (call.is_a?(ast::SuperNode) && call.block.after.terminal?)
                  method = Enumerator.produce(call.parent, &:parent).find { it.is_a?(ast::MethodDefinitionNode) }
                  remaining << [method, owner] if call.is_a?(ast::YieldNode)
                  remaining.concat(bindings.map { |_, block| [method, block] }) if call.is_a?(ast::SuperNode)
                end
                table = @current_types.merge(completion.table)
                propagated = completion.with(source: call, table:, handled: @handled.dup)
                @transfers.fetch(:origins)[propagated] = remaining.uniq
                route_completion(propagated)
              end
              nil
            end

            def record_invocation(members, arguments, block_type)
              members.each do |literal|
                invocations = @invocations[literal] ||= []
                next if invocations.include?([arguments, block_type])

                invocations << [arguments, block_type]
                @changed = true
              end
              nil
            end

            def with_current_types(variables)
              saved = @current_types
              @current_types = {}.compare_by_identity
              variables.each { @current_types[it] = it.type }
              result = yield
              @current_types = saved
              result
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- keep provisional exits separate from confirmed dead code
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- infer the rest for node annotations without routing its exits
            def infer_statements(terminal)
              depth = @completions.size
              @completions << nil if terminal.reachable == false
              type = :nil
              statement = terminal.after
              until statement.terminal?
                collector = @completions.last || []
                count = collector.size
                type = infer_node(statement)
                if collector.size > count && collector.drop(count).any? { it.kind == :pending }
                  type = nil
                  break
                end
                break if type == :never

                statement = statement.after
              end
              unless statement.terminal?
                # Confirmed dead jumps retain their type contributions. Provisional ones wait for the next round.
                @completions << (type == :never ? nil : false)
                statement = statement.after
                until statement.terminal?
                  infer_node(statement)
                  statement = statement.after
                end
              end
              @completions.pop(@completions.size - depth)
              type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of node it infers
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of node it infers
            def infer_node(node)
              case node
              in Compiler::ASTIR::BareRubyAST::IntegerNode[value:] then integer_type(value)
              in Compiler::ASTIR::BareRubyAST::FloatNode then :Float
              in Compiler::ASTIR::BareRubyAST::StringNode then :String
              in Compiler::ASTIR::BareRubyAST::SymbolNode then :Symbol
              in Compiler::ASTIR::BareRubyAST::InterpolatedStringNode
                part = node.parts.after
                until part.terminal?
                  infer_node(part)
                  part = part.after
                end
                :String
              in Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode then infer_embedded_statements(node)
              in Compiler::ASTIR::BareRubyAST::ArrayNode then node.type = infer_array(node)
              in Compiler::ASTIR::BareRubyAST::RangeNode then node.type = infer_range(node)
              in Compiler::ASTIR::BareRubyAST::TrueNode | Compiler::ASTIR::BareRubyAST::FalseNode then :Bool
              in Compiler::ASTIR::BareRubyAST::NilNode then :nil
              in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode then infer_read(node)
              in Compiler::ASTIR::BareRubyAST::ConstantReadNode then infer_constant_read(node)
              in Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode | Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode
                infer_storage_read(node)
              in Compiler::ASTIR::BareRubyAST::ClassVariableReadNode then infer_class_variable_read(node)
              in Compiler::ASTIR::BareRubyAST::WriteNode then infer_write(node)
              in Compiler::ASTIR::BareRubyAST::OrWriteNode | Compiler::ASTIR::BareRubyAST::AndWriteNode
                node.type = infer_logical_write(node)
              in Compiler::ASTIR::BareRubyAST::CallNode then node.type = infer_call(node)
              in Compiler::ASTIR::BareRubyAST::SuperNode then node.type = infer_super(node)
              in Compiler::ASTIR::BareRubyAST::NewInstanceNode then infer_new_instance(node)
              in Compiler::ASTIR::BareRubyAST::ProcCallNode then node.type = infer_proc_call(node)
              in Compiler::ASTIR::BareRubyAST::RaiseExceptionNode then infer_raise_exception(node)
              in Compiler::ASTIR::BareRubyAST::PrimitiveCallNode then infer_primitive_call(node)
              in Compiler::ASTIR::BareRubyAST::YieldNode then node.type = infer_yield(node)
              in Compiler::ASTIR::BareRubyAST::LambdaNode then infer_lambda(node)
              in Compiler::ASTIR::BareRubyAST::IfNode then node.type = infer_if(node)
              in Compiler::ASTIR::BareRubyAST::AndNode | Compiler::ASTIR::BareRubyAST::OrNode
                node.type = infer_short_circuit(node)
              in Compiler::ASTIR::BareRubyAST::CaseNode then node.type = infer_case(node)
              in Compiler::ASTIR::BareRubyAST::CaseSubjectNode
                case_node = node.parent
                case_node = case_node.parent until case_node.is_a?(Compiler::ASTIR::BareRubyAST::CaseNode)
                @subject_types[case_node]
              in Compiler::ASTIR::BareRubyAST::StatementsNode then node.type = infer_statements(node.body)
              in Compiler::ASTIR::BareRubyAST::BeginNode then node.type = infer_begin(node)
              in Compiler::ASTIR::BareRubyAST::RetryNode then infer_retry(node)
              in Compiler::ASTIR::BareRubyAST::WhileNode | Compiler::ASTIR::BareRubyAST::UntilNode
                node.type = infer_loop(node)
              in Compiler::ASTIR::BareRubyAST::BreakNode | Compiler::ASTIR::BareRubyAST::NextNode |
                 Compiler::ASTIR::BareRubyAST::ReturnNode
                infer_jump(node)
              in Compiler::ASTIR::BareRubyAST::ClassNode | Compiler::ASTIR::BareRubyAST::ModuleNode |
                 Compiler::ASTIR::BareRubyAST::SingletonClassNode
                scope = node.body.after
                node.type = with_current_types([scope.variables.after]) { infer_statements(scope.body) }
              else nil
              end
            end

            def infer_read(read)
              type = @current_types.fetch(read.variable, :nil)
              if @rewritten.key?(read.variable) || outside_deferred_block?(read.variable)
                type = least_upper_bound(type, read.variable.type)
              end
              read.type = type
              widen(read.variable, type)
              type
            end

            def outside_deferred_block?(variable)
              block = @deferred_blocks.last
              return false unless block

              node = variable.parent
              node = node.parent until node.nil? || node.equal?(block)
              node.nil?
            end

            # rubocop:disable-next Metrics/AbcSize -- one method finds the owners of a read and adds the error of reading before every owner is assigned
            def infer_constant_read(read)
              receiver_type = infer_statements(read.receiver) unless read.receiver.after.terminal?
              read.owners = constant_owners(read, receiver_type)
              class_constant = @definitions.dig(read.owners.last, :constants, read.name) if read.owners.any?
              raise_failures([:NameError], source: read) if read.owners.any? && !class_constant
              read.type = constant_type(read.owners, read.name)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows the three forms of a constant to the definitions it reaches
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows the three forms of a constant to the definitions it reaches
            def constant_owners(node, receiver_type)
              name = node.name
              search =
                if !node.qualified
                  lexical = lexical_classes(node)
                  module_body = @definitions.dig(lexical.first, :kind) == :module
                  [*lexical, *ancestors(lexical.first || :Object), *(ancestors(:Object) if module_body)]
                elsif node.receiver.after.terminal? then ancestors(:Object)
                else
                  base = non_nil_type(receiver_type).to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
                  base == :Object ? ancestors(base) : ancestors(base).take_while { it != :Object }
                end
              candidates = search.uniq.select do |owner|
                @definitions.dig(owner, :constants, name) || @constant_types.key?([owner, name])
              end
              class_index = candidates.index { @definitions.dig(it, :constants, name) }
              class_index ? candidates[..class_index] : candidates
            end

            def constant_type(owners, name)
              types = owners.map do |owner|
                class_constant = @definitions.dig(owner, :constants, name)
                @constant_types[[owner, name]] || (:"#<Class:#{class_constant}>" if class_constant)
              end
              types.reduce { |type_name, other| least_upper_bound(type_name, other) }
            end

            def constant_write_owner(target, receiver_type)
              return lexical_classes(target).first || :Object unless target.qualified
              return :Object if target.receiver.after.terminal?
              return unless receiver_type&.start_with?("#<Class:")

              non_nil_type(receiver_type).to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
            end

            def widen_constant(owner, name, type_name)
              key = [owner, name]
              type = least_upper_bound(constant_type([owner], name), type_name)
              return if @constant_types.key?(key) && type == @constant_types[key]

              @constant_types[key] = type
              @changed = true
              nil
            end

            def infer_storage_read(read)
              key = storage_key(read)
              return read.type = range_member_type(*key) if key in [/\ARange\[/, :@begin | :@end | :@exclude_end]

              widen_storage(key, :nil)
              read.type = @storage_types[key]
            end

            # A literal writes its ends without an assignment, so their types come from the type of the range.
            def range_member_type(range_type, name)
              return :Bool if name == :@exclude_end

              range_type[/\[(.*), (.*)\]/, name == :@begin ? 1 : 2].to_sym
            end

            def storage_key(node)
              return node.name if node in Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode |
                                          Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode

              scope = node.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              [scope.variables.after.type, node.name]
            end

            def widen_storage(key, type_name)
              type = least_upper_bound(@storage_types.fetch(key, :nil), type_name)
              return if @storage_types.key?(key) && type == @storage_types[key]

              @storage_types[key] = type
              @changed = true
              nil
            end

            def infer_class_variable_read(read)
              read.owners = class_variable_owners(read)
              failures = [(:NameError if read.owners.any?), (:RuntimeError if read.owners.size > 1)]
              raise_failures(failures.compact, source: read)
              read.type = class_variable_type(read.owners, read.name)
            end

            def class_variable_owners(node)
              base = lexical_classes(node).find { !it.start_with?("#<Class:") }
              ancestors(base).select { @class_variable_types.key?([it, node.name]) }
            end

            def class_variable_type(owners, name)
              types = owners.map { @class_variable_types[[it, name]] }
              types.reduce { |type_name, other| least_upper_bound(type_name, other) }
            end

            def widen_class_variable(owner, name, type_name)
              key = [owner, name]
              type = least_upper_bound(@class_variable_types[key], type_name)
              return if @class_variable_types.key?(key) && type == @class_variable_types[key]

              @class_variable_types[key] = type
              @changed = true
              nil
            end

            def lexical_classes(node)
              parent = node.parent
              return [] if parent.nil?
              return lexical_classes(parent) unless parent in Compiler::ASTIR::BareRubyAST::ClassNode |
                                                              Compiler::ASTIR::BareRubyAST::ModuleNode |
                                                              Compiler::ASTIR::BareRubyAST::SingletonClassNode

              body_self = parent.body.after.variables.after.type.to_s
              [body_self.delete_prefix("#<Class:").delete_suffix(">").to_sym, *lexical_classes(parent)]
            end

            def reachable_sides(type, terminal)
              return [true, true] if type.nil?

              last = terminal.before
              true_side = type != :nil && !last.is_a?(Compiler::ASTIR::BareRubyAST::FalseNode)
              false_side = (%i[nil never Bool].include?(type) || type.end_with?("?")) &&
                           !last.is_a?(Compiler::ASTIR::BareRubyAST::TrueNode)
              [true_side, false_side]
            end

            def infer_reachable(terminal, reachable, &)
              terminal.reachable = reachable
              block_given? ? yield : infer_statements(terminal)
            end

            def infer_if(node)
              entry = @current_types.dup
              node.statements.reachable, node.subsequent.reachable =
                reachable_sides(infer_statements(node.predicate), node.predicate)
              branches = [[node.statements, @current_types], [node.subsequent, @current_types]]
              @current_types = entry
              infer_branches(branches)
            end

            def infer_short_circuit(node)
              left_type = infer_statements(node.left)
              true_side, false_side = reachable_sides(left_type, node.left)
              and_node = node.is_a?(Compiler::ASTIR::BareRubyAST::AndNode)
              passed_type = and_node ? falsy_type(left_type) : non_nil_type(left_type)
              right_side = and_node ? true_side : false_side
              least_upper_bound(passed_type, skippable { infer_reachable(node.right, right_side) })
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method follows the conditions of every when in the order they are evaluated
            def infer_case(node)
              entry = @current_types.dup
              @subject_types[node] = infer_statements(node.predicate)
              branches = []
              when_node = node.conditions.after
              until when_node.terminal?
                tables = []
                condition = when_node.conditions.after
                until condition.terminal?
                  infer_node(condition)
                  tables << @current_types.dup
                  condition = condition.after
                end
                branches << [when_node.statements, merge_tables(tables)]
                when_node = when_node.after
              end
              branches << [node.else_clause, @current_types]
              @current_types = entry
              infer_branches(branches)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method follows the condition, the body and the jumps of a loop in the order they are evaluated
            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- the loop consumes transfers only after their cleanup has run
            def infer_loop(node)
              @current_types = merge_tables([@current_types, @loop_tables[node]].compact)
              predicate_type, predicate_exits = collect_completions { infer_statements(node.predicate) }
              true_side, false_side = reachable_sides(predicate_type, node.predicate)
              exit_table = @current_types
              @current_types = exit_table.dup
              continue_side = node.is_a?(Compiler::ASTIR::BareRubyAST::UntilNode) ? false_side : true_side
              body_type, body_exits = collect_completions { infer_reachable(node.statements, continue_side) }
              local, outgoing = (predicate_exits + body_exits).partition { it.target.equal?(node) }
              outgoing.each { route_completion(it) }
              breaks, following = local.partition { it.kind == :break }
              next_tables = following.map(&:table)
              next_tables << @current_types unless body_type == :never
              join_loop_table(node, next_tables)
              @current_types = merge_tables([exit_table, *breaks.map(&:table)])
              breaks.map(&:type).reduce(:nil) { |type_name, other| least_upper_bound(type_name, other) }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of jump and the node it jumps to
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of jump and the node it jumps to
            def infer_jump(node)
              type = infer_statements(node.value)
              target = node.target
              orphaned =
                case node
                in Compiler::ASTIR::BareRubyAST::ReturnNode if target
                  @deferred_blocks.any? { inside?(node, it) && inside?(it, target) && !lambda_literal?(it) }
                in Compiler::ASTIR::BareRubyAST::BreakNode if target.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
                  @deferred_blocks.any? { it.equal?(target) } && !lambda_literal?(target) &&
                  !(target.parent in { callee: { kind: :builtin_def, name: :proc } })
                else false
                end
              raise_failures([:LocalJumpError], source: node) if orphaned

              kind = case node
                     in Compiler::ASTIR::BareRubyAST::ReturnNode then :return
                     in Compiler::ASTIR::BareRubyAST::BreakNode then :break
                     in Compiler::ASTIR::BareRubyAST::NextNode then :next
                     end
              completion = Completion.new(kind:, source: node, target:, type: type == :never ? :nil : type,
                                          table: @current_types.dup,
                                          exception_class: nil, exception_origin: nil, handled: @handled.dup)
              route_completion(completion)
              :never
            end

            # rubocop:disable-next Metrics/MethodLength -- one method infers every branch from its own table and merges the types and the tables of the branches that end
            def infer_branches(branches)
              entry = @current_types
              types = []
              tables = []
              branches.each do |terminal, table|
                @current_types = table.dup
                type = infer_statements(terminal)
                types << type
                tables << @current_types unless type == :never
              end
              @current_types = tables.empty? ? entry : merge_tables(tables)
              types.reduce { |type_name, other| least_upper_bound(type_name, other) }
            end

            def merge_tables(tables)
              merged = {}.compare_by_identity
              tables.flat_map(&:keys).uniq.each do |variable|
                types = tables.map { it.fetch(variable, :nil) }
                merged[variable] = types.reduce { |type_name, other| least_upper_bound(type_name, other) }
              end
              merged
            end

            def join_loop_table(node, tables)
              return if tables.empty?

              joined = merge_tables([@loop_tables[node], *tables].compact)
              return if joined == @loop_tables[node]

              @loop_tables[node] = joined
              @changed = true
              nil
            end

            def skippable
              skip_table = @current_types.dup
              result = yield
              types = result.is_a?(Hash) ? result.values : [result]
              @current_types = merge_tables([skip_table, *([@current_types] unless types.include?(:never))])
              result
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of target of an assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of target of an assignment
            def infer_write(write)
              case write.target.after
              in Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode[variable:]
                type = infer_statements(write.value)
                value_type = type == :never ? :nil : type
                widen(variable, value_type)
                @current_types[variable] = value_type
                if outside_deferred_block?(variable) && !@rewritten.key?(variable)
                  @rewritten[variable] = true
                  @changed = true
                end
                type
              in Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode |
                 Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode => target
                type = infer_statements(write.value)
                key = storage_key(target)
                widen_storage(key, type == :never ? :nil : type)
                target.type = @storage_types[key]
                type
              in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode => target
                type = infer_statements(write.value)
                base = lexical_classes(target).find { !it.start_with?("#<Class:") }
                widen_class_variable(base, target.name, nil) if base
                target.owners = class_variable_owners(target)
                raise_failures([:RuntimeError], source: write) if target.owners.size > 1
                target.owners.each { widen_class_variable(it, target.name, type == :never ? :nil : type) }
                target.type = class_variable_type(target.owners, target.name)
                type
              in Compiler::ASTIR::BareRubyAST::ConstantTargetNode => target
                receiver_type = infer_statements(target.receiver) unless target.receiver.after.terminal?
                type = infer_statements(write.value)
                owner = constant_write_owner(target, receiver_type)
                if owner
                  widen_constant(owner, target.name, type == :never ? :nil : type)
                  target.type = constant_type([owner], target.name)
                end
                type
              else nil
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of target of an assignment
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of target of an assignment
            def infer_logical_write(write)
              or_write = write.is_a?(Compiler::ASTIR::BareRubyAST::OrWriteNode)
              case write.target.after
              in Compiler::ASTIR::BareRubyAST::ConstantTargetNode => target
                receiver_type = infer_statements(target.receiver) unless target.receiver.after.terminal?
                target.owners = constant_owners(target, receiver_type)
                class_constant = @definitions.dig(target.owners.last, :constants, target.name) if target.owners.any?
                raise_failures([:NameError], source: write) if !or_write && target.owners.any? && !class_constant
                current_type = constant_type(target.owners, target.name)
                reachable = or_write || reachable_sides(current_type, write.target).first
                value_type = skippable { infer_reachable(write.value, reachable) }
                owner = constant_write_owner(target, receiver_type)
                if owner
                  widen_constant(owner, target.name, value_type == :never ? :nil : value_type)
                  target.type = constant_type([owner], target.name)
                end
                least_upper_bound(or_write ? non_nil_type(current_type) : falsy_type(current_type), value_type)
              in Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode => target
                base = lexical_classes(target).find { !it.start_with?("#<Class:") }
                widen_class_variable(base, target.name, nil) if or_write && base
                target.owners = class_variable_owners(target)
                failures = [(:NameError if !or_write && target.owners.any?), (:RuntimeError if target.owners.size > 1)]
                raise_failures(failures.compact, source: write)
                current_type = class_variable_type(target.owners, target.name)
                reachable = or_write || reachable_sides(current_type, write.target).first
                value_type = skippable { infer_reachable(write.value, reachable) }
                target.owners.each { widen_class_variable(it, target.name, value_type == :never ? :nil : value_type) }
                target.type = class_variable_type(target.owners, target.name)
                least_upper_bound(or_write ? non_nil_type(current_type) : falsy_type(current_type), value_type)
              else nil
              end
            end

            def infer_safe_navigation(terminal, receiver_type, &)
              skippable { infer_reachable(terminal, non_nil_type(receiver_type) != :never, &) }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows a call in the order it evaluates
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows a call in the order it evaluates
            def infer_call(call)
              receiver = call.receiver.after
              if receiver.terminal?
                scope = call.parent
                until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                  scope = scope.parent
                  scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                end
                receiver_type = scope.variables.after.type
              else
                receiver_type = infer_node(receiver)
              end
              safe_navigation = call.safe_navigation
              nilable = receiver_type&.end_with?("?")
              value_type = nilable || safe_navigation ? non_nil_type(receiver_type) : receiver_type
              argument_types =
                if safe_navigation then infer_safe_navigation(call.arguments, receiver_type) { infer_arguments(call) }
                else infer_arguments(call)
                end
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = call.block.after
              block_type =
                case block
                in Compiler::ASTIR::BareRubyAST::BlockNode then proc_type(block)
                in Compiler::ASTIR::BareRubyAST::BlockArgumentNode then infer_statements(block.expression)
                else nil
                end
              rows = lookup_method(value_type, call.name) if value_type
              callee, parameters = resolve_call(value_type, rows, arguments, block_type)
              call.callee = callee
              nil_rows = lookup_method(:nil, call.name)
              call.nil_callee, nil_parameters =
                (resolve_call(:nil, nil_rows, arguments, block_type) if nilable && !safe_navigation)
              @mismatched_callees << [call, :callee] if callee && !parameters
              @mismatched_callees << [call, :nil_callee] if call.nil_callee && !nil_parameters
              if block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
                deferred = (callee && keeps_block?(value_type, rows.first)) ||
                           (call.nil_callee && keeps_block?(:nil, nil_rows.first))
                retarget_returns(block, block.body.after) if callee in { kind: :builtin_def, name: :lambda }
                infer_block(block, deferred)
              end
              argument_types.keys.zip(parameters) { |argument, parameter| argument.parameter = parameter } if parameters
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              nil_path_rows = parameters ? place_nil_argument_paths(call, rows, value_type, positional_types) : []
              literal_type = (block_type if block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode))
              accepted = [(callee if parameters), (call.nil_callee if nil_parameters), *nil_path_rows].compact
              raise_classes(accepted.flat_map { @raised.fetch(it, []) }, source: call)
              @transfers.fetch(:blocks)[call] = proc_type?(block_type) ? proc_members(non_nil_type(block_type)) : []
              _, transfers = collect_completions { accepted.each { propagate_transfers(call, it) } }
              breaks, outgoing = transfers.partition { it.kind == :break && it.target.equal?(block) }
              outgoing.each { route_completion(it) }
              break_type = breaks.map(&:type).reduce { |left, right| least_upper_bound(left, right) }
              value_failures = []
              value_failures << failure_class(rows, callee, parameters) if value_type && value_type != :never
              nil_failures = []
              nil_failures << failure_class(nil_rows, call.nil_callee, nil_parameters) if nilable && !safe_navigation
              failures = value_failures + nil_failures
              undetermined = arguments.any? { |_name, argument_type| argument_type.nil? }
              call.failure_class = undetermined ? nil : value_failures.first
              call.nil_failure_class = undetermined ? nil : nil_failures.first
              failures << nil if safe_navigation && value_type != receiver_type
              nil_path_rows.each { failures << (:TypeError unless it) }
              if (callee in { kind: :builtin_def, name: :proc }) && block.is_a?(Compiler::ASTIR::BareRubyAST::BlockArgumentNode)
                failures << (:ArgumentError if block_type&.end_with?("?"))
              end
              raise_failures(failures.compact.uniq, source: call) if failures.include?(nil)
              mismatched = accepted.empty? && !(callee || call.nil_callee).nil?
              return_types = accepted.map { callee_type(it, block_type, literal_type) }
              type = return_types.reduce { |type_name, other| least_upper_bound(type_name, other) }
              type = :never if mismatched
              if break_type && !mismatched && !(callee in { kind: :builtin_def, name: :proc | :lambda })
                tables = breaks.map(&:table)
                tables << @current_types unless type == :never
                @current_types = merge_tables(tables)
                type = least_upper_bound(type, break_type)
              end
              type = (argument_types.values.last unless value_type == :never) if call.attribute_write && !mismatched
              safe_navigation && value_type != receiver_type ? least_upper_bound(type, :nil) : type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the method around a super, its owner and the next method after the owner and binds the arguments to it
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the method around a super, its owner and the next method after the owner and binds the arguments to it
            def infer_super(super_node)
              method_definition = super_node.parent
              until method_definition.nil? || method_definition.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                method_definition = method_definition.parent
              end
              argument_types = infer_arguments(super_node)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = super_node.block.after
              block_type =
                case block
                in Compiler::ASTIR::BareRubyAST::BlockNode then proc_type(block)
                in Compiler::ASTIR::BareRubyAST::BlockArgumentNode then infer_statements(block.expression)
                else nil
                end
              if method_definition
                self_type = method_definition.body.after.variables.after.type
                original, = @instances.find { |_, instances| instances.values.any? { it.equal?(method_definition) } }
                owner, = @definitions.find { |_, entry| entry[:methods][original.name]&.any? { it.equal?(original) } }
                rows = lookup_method(self_type, original.name, after: owner)
              end
              if method_definition && block.terminal?
                received_type = @block_types[method_definition]
                members = yielded_members(method_definition)
                block_type =
                  if @block_keys.fetch(method_definition, []).empty? then :nil
                  elsif !proc_type?(received_type) then received_type
                  elsif members.any?
                    numbers = members.map { @proc_numbers[it] }.sort.join(",")
                    :"Proc{#{numbers}}#{"?" if received_type.end_with?("?")}"
                  end
              end
              callee, parameters = resolve_call(self_type, rows, arguments, block_type)
              super_node.callee = callee
              mismatched = callee && !parameters
              @mismatched_callees << [super_node, :callee] if mismatched
              if block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode)
                deferred = callee && keeps_block?(self_type, rows.first)
                retarget_returns(block, block.body.after) if callee in { kind: :builtin_def, name: :lambda }
                infer_block(block, deferred)
              end
              argument_types.keys.zip(parameters) { |argument, parameter| argument.parameter = parameter } if parameters
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              nil_path_rows = parameters ? place_nil_argument_paths(super_node, rows, self_type, positional_types) : []
              return :never if mismatched

              literal_type = (block_type if block.is_a?(Compiler::ASTIR::BareRubyAST::BlockNode))
              accepted = [(callee if parameters), *nil_path_rows].compact
              raise_classes(accepted.flat_map { @raised.fetch(it, []) }, source: super_node)
              @transfers.fetch(:blocks)[super_node] =
                proc_type?(block_type) ? proc_members(non_nil_type(block_type)) : []
              _, transfers = collect_completions { accepted.each { propagate_transfers(super_node, it) } }
              breaks, outgoing = transfers.partition { it.kind == :break && it.target.equal?(block) }
              outgoing.each { route_completion(it) }
              break_type = breaks.map(&:type).reduce { |left, right| least_upper_bound(left, right) }
              raise_failures([:TypeError], source: super_node) unless nil_path_rows.all?
              return_types = accepted.map { callee_type(it, block_type, literal_type) }
              type = return_types.reduce { |type_name, other| least_upper_bound(type_name, other) }
              return type unless break_type && !(callee in { kind: :builtin_def, name: :proc | :lambda })

              tables = breaks.map(&:table)
              tables << @current_types unless type == :never
              @current_types = merge_tables(tables)
              least_upper_bound(type, break_type)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the self around it, binds the arguments to initialize and returns the class it creates or never
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the self around it, binds the arguments to initialize and returns the class it creates or never
            def infer_new_instance(new_instance)
              scope = new_instance.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              instance_type = scope.variables.after.type.to_s.delete_prefix("#<Class:").delete_suffix(">").to_sym
              argument_types = infer_arguments(new_instance)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = new_instance.block.after
              block_type = infer_statements(block.expression) unless block.terminal?
              rows = lookup_method(instance_type, :initialize)
              callee, parameters = resolve_call(instance_type, rows, arguments, block_type)
              new_instance.callee = callee
              mismatched = callee && !parameters
              @mismatched_callees << [new_instance, :callee] if mismatched
              argument_types.keys.zip(parameters) { |argument, parameter| argument.parameter = parameter } if parameters
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              @transfers.fetch(:blocks)[new_instance] =
                proc_type?(block_type) ? proc_members(non_nil_type(block_type)) : []
              if parameters
                nil_path_rows = place_nil_argument_paths(new_instance, rows, instance_type, positional_types)
                raise_classes([callee, *nil_path_rows].compact.flat_map { @raised.fetch(it, []) }, source: new_instance)
                raise_failures([:TypeError], source: new_instance) unless nil_path_rows.all?
                propagate_transfers(new_instance, callee)
              end
              return :never if mismatched
              return instance_type unless callee

              type = callee.return_variable.type
              [nil, :never].include?(type) ? type : instance_type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the Proc in the self around it, records the arguments in its literals and returns their type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the Proc in the self around it, records the arguments in its literals and returns their type
            def infer_proc_call(proc_call)
              scope = proc_call.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              proc_type = scope.variables.after.type
              argument_types = infer_arguments(proc_call)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = proc_call.block.after
              block_type = block.terminal? ? :nil : infer_statements(block.expression)
              members = proc_type?(proc_type) ? proc_members(non_nil_type(proc_type)) : []
              proc_call.callees = callees(members)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              raise_classes(accepted.flat_map { @raised.fetch(it, []) }, source: proc_call)
              accepted.each { propagate_transfers(proc_call, it) }
              raise_failures([:ArgumentError], source: proc_call) if accepted.any? && accepted.size < members.size
              return unless proc_type?(proc_type)

              record_invocation(members, arguments, block_type)
              invoked_type(members, arguments)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength -- one method infers the protected body, the else clause and the rescue clauses and merges the types and the tables of the ways that end
            # rubocop:disable-next Metrics/PerceivedComplexity -- retry returns to the body before ordinary exits run cleanup
            def infer_begin(node)
              @current_types = merge_tables([@current_types, @loop_tables[node]]) if @loop_tables.key?(node)
              body_type, raised = collect_completions { infer_statements(node.statements) }
              normal_type = raised.any? { it.kind == :pending } ? :never : body_type
              outgoing = []
              if node.else_clause
                else_type, outgoing = collect_completions { infer_reachable(node.else_clause, normal_type != :never) }
                normal_type = else_type unless normal_type == :never
              end
              normal_table = @current_types
              normal = Completion.new(kind: :normal, source: node, target: nil, type: normal_type, table: normal_table,
                                      exception_class: nil, exception_origin: nil, handled: @handled.dup)
              outgoing.concat(infer_rescue_clauses(node, raised))
              awaiting_result = normal_type.nil? && outgoing.any? { it.kind == :pending }
              outgoing << normal unless normal_type == :never || awaiting_result
              pending, leaving = outgoing.partition { it.kind == :pending }
              pending.each { route_completion(it) }
              retries, exits = leaving.partition { it.kind == :retry && it.target.equal?(node) }
              retry_tables = retries.map do |retry_exit|
                retry_exit.table.reject { |variable, _| inside?(variable, node) }
              end
              join_loop_table(node, retry_tables)
              endings = ensured_exits(node, exits).flat_map { |key, completions| infer_ensure(node, key, completions) }
              normal_endings, transfers = endings.partition { it.kind == :normal }
              transfers.each { route_completion(it) }
              end_tables = normal_endings.map(&:table)
              @current_types = end_tables.empty? ? normal_table : merge_tables(end_tables)
              return nil if normal_endings.empty? && (pending.any? || transfers.any? { it.kind == :pending })

              normal_endings.map(&:type).reduce(:never) { |type_name, other| least_upper_bound(type_name, other) }
            end

            def infer_retry(node)
              completion = Completion.new(kind: :retry, source: node, target: node.target, type: nil,
                                          table: @current_types.dup, exception_class: nil, exception_origin: nil,
                                          handled: @handled.dup)
              route_completion(completion)
              :never
            end

            # A C++ catch clause knows the class of an exception but not which call raised it, so the exceptions of one
            # class that leave the same chain cannot have a copy of the ensure clause for each call.
            def ensured_exits(node, exits)
              exits.group_by do |completion|
                left = completion.source
                left = left.parent until left.equal?(node) || left.parent.equal?(node)
                owner = left.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode) ? left : node
                place = completion.kind == :exception ? left.sub_code_block_name : completion.source
                [owner, completion.kind, place, completion.target, completion.exception_class]
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- the pending exits and the local types must use the same copy
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- the pending exits and the local types must use the same copy
            def infer_ensure(node, key, completions)
              owner = key.first
              chain = owner.equal?(node) ? node.ensure_clause : owner.ensure_clauses
              return completions if chain.after.terminal?

              @ensure_templates[owner] ||= [chain.after.detach, chain]
              completion = completions.first
              copy = ensure_copy(owner, key, completion)
              @inferred[copy] = true
              @current_types = merge_tables(completions.map(&:table))
              handled = @handled
              @handled = completion.handled.dup
              @handled << [completion.exception_class, true] if completion.kind == :exception
              @handled << [owner.exception_class, false] if owner.is_a?(Compiler::ASTIR::BareRubyAST::RescueNode)
              type, outgoing = collect_completions { infer_reachable(copy.statements, true) }
              @handled = handled
              origins = @transfers.fetch(:origins)
              settled = type != :never && outgoing.none? { it.kind == :pending }
              inherited = completions.flat_map { origins.fetch(it, []) }
              outgoing.each { origins[it] = (origins.fetch(it, []) + inherited).uniq }
              return outgoing unless settled

              left = completions.map { it.with(table: @current_types) }
              left.zip(completions) { |leaving, arrival| origins[leaving] = origins.fetch(arrival, []) }
              outgoing + left
            end

            def ensure_copy(node, key, completion)
              copies = @ensure_copies[node] ||= {}
              template, chain = @ensure_templates.fetch(node)
              copy = copies[key] ||= template.duplicate.tap { chain.insert_before(it) }
              copy.kind, copy.source, copy.target, copy.exception_class =
                completion.to_h.values_at(:kind, :source, :target, :exception_class)
              copy
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method matches every exception to the first clause that catches it and infers a copy of the clause for each class
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method matches every exception to the first clause that catches it and infers a copy of the clause for each class
            def infer_rescue_clauses(node, raised)
              copies = {}.compare_by_identity
              @rescue_copies.each do |original, by_class|
                by_class.each_value { copies[it] = true unless it.equal?(original) }
              end
              clauses = []
              clause = node.rescue_clauses.after
              until clause.terminal?
                clauses << clause unless copies.key?(clause)
                clause = clause.after
              end
              clauses.each { @rescue_templates[it] ||= it.duplicate }
              caught = clauses.to_h { [it, []] }.compare_by_identity
              tried = {}.compare_by_identity
              handled_anywhere = [:RuntimeError, *@rescue_copies.each_value.flat_map(&:keys)].uniq
              outgoing = []
              exceptions, transfers = raised.partition { it.kind == :exception }
              outgoing.concat(transfers)
              expanded = exceptions.flat_map do |completion|
                next completion unless completion.exception_class == :current

                handled_anywhere.map { completion.with(exception_class: it) }
              end
              expanded.each do |completion|
                ancestor_names = ancestors(completion.exception_class)
                catcher = clauses.find do |candidate|
                  tried[candidate] = true
                  rescued_classes(candidate).any? { ancestor_names.include?(it) }
                end
                (catcher ? caught.fetch(catcher) : outgoing) << completion
              end
              entry = @current_types
              # rubocop:disable-next Metrics/BlockLength -- the unreachable clause and its reachable copies use different inputs
              clauses.each do |original|
                original.exceptions.reachable = tried.key?(original)
                by_class = caught[original].group_by(&:exception_class)
                if by_class.empty?
                  @inferred[original] = true
                  original.exception_class = nil
                  original.statements.reachable = false
                  rescued_classes(original)
                  @current_types = entry.dup
                  collect_completions { infer_statements(original.statements) }
                  next
                end

                by_class.each do |class_name, arrivals|
                  copy = rescue_copy(original, class_name)
                  copy.variable.type = nil if copy.statements.reachable == false && copy.variable&.parent.equal?(copy)
                  copy.exceptions.reachable = true
                  copy.statements.reachable = true
                  rescued_classes(copy)
                  @current_types = merge_tables(arrivals.map(&:table))
                  if copy.variable
                    @current_types[copy.variable] = class_name
                    widen(copy.variable, class_name)
                  end
                  @handled << [class_name, true]
                  type, transfers = collect_completions { infer_statements(copy.statements) }
                  @handled.pop
                  outgoing.concat(transfers)
                  next if type == :never || transfers.any? { it.kind == :pending }

                  outgoing << Completion.new(kind: :normal, source: copy, target: nil, type:, table: @current_types,
                                             exception_class: nil, exception_origin: nil, handled: @handled.dup)
                end
              end
              @current_types = entry
              outgoing
            end

            # rubocop:disable-next Metrics/MethodLength -- keep dead jumps out of the cleanup pipeline
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity -- preserve type contributions from unreachable jumps without running cleanup
            def route_completion(completion)
              destination = @completions.last
              if destination.nil? && %i[return break next].include?(completion.kind)
                target = completion.target
                ancestor = Enumerator.produce(completion.source.parent, &:parent).find do |parent|
                  parent.nil? || parent.equal?(target) ||
                    (parent.is_a?(Compiler::ASTIR::BareRubyAST::BeginNode) && !parent.ensure_clause.after.terminal?)
                end
                destination = @completions.rfind(&:itself) if ancestor.equal?(target)
              end
              destination.push(completion) if destination.is_a?(Array)
              nil
            end

            def rescue_copy(rescue_node, class_name)
              copies = @rescue_copies[rescue_node] ||= {}
              copy = copies[class_name] ||= begin
                copy = copies.empty? ? rescue_node : @rescue_templates[rescue_node].duplicate
                copies.values.last.insert_after(copy) unless copies.empty?
                @changed = true
                copy
              end
              copy.exception_class = class_name
              @inferred[copy] = true
              copy
            end

            def rescued_classes(rescue_node)
              class_names = []
              exception = rescue_node.exceptions.after
              until exception.terminal?
                exception_type = non_nil_type(infer_node(exception)).to_s
                class_names << exception_type.delete_prefix("#<Class:").delete_suffix(">").to_sym
                exception = exception.after
              end
              class_names.empty? ? [:StandardError] : class_names
            end

            def failure_class(rows, callee, parameters)
              if rows.nil? then :NoMethodError
              elsif callee.nil? then :TypeError
              elsif parameters.nil? then :ArgumentError
              end
            end

            def collect_completions
              @completions << []
              result = yield
              [result, @completions.pop]
            end

            def raise_failures(class_names, source:)
              fail_with(class_names, node: source)
              callees = class_names.filter_map { @failures[it]&.callee }
              raise_classes([*callees.flat_map { @raised.fetch(it, []) }, *class_names], source:)
            end

            def fail_with(class_names, node:)
              @failed_classes.concat(class_names - @failed_classes)
              node_classes = @failing_nodes[node] ||= []
              node_classes.concat(class_names - node_classes)
              nil
            end

            # The initialize of one of these exceptions may fail with another class, which this loop then reaches.
            # rubocop:disable-next Metrics/MethodLength -- one loop binds the initialize of every exception a failure creates
            def infer_failures
              @failed_classes.each do |class_name|
                next unless @definitions.key?(class_name)

                failure = @failures[class_name] ||=
                  Compiler::ASTIR::BareRubyAST::RaiseExceptionNode.new(span: nil, forwarding: false)
                failure.exception_class = class_name
                rows = lookup_method(class_name, :initialize)
                failure.callee, parameters = resolve_call(class_name, rows, [], nil)
                mismatched = failure.callee && !parameters
                failure.failure_class = (:ArgumentError if mismatched)
                @mismatched_callees << [failure, :callee] if mismatched
              end
              nil
            end

            def place_failures
              definitions = @failures.slice(*@failed_classes).transform_values { failure_definition(it) }
              definitions.each_value { @root.failures.insert_before(it) }
              @failing_nodes.each do |node, class_names|
                definitions.values_at(*class_names).compact.each do |callee|
                  node.failures.insert_before(Compiler::ASTIR::BareRubyAST::FailureNode.new(span: node.span, callee:))
                end
              end
              nil
            end

            # An expression that raises an exception such as NameError without a raise calls this definition. Its only
            # statement raises the exception.
            # rubocop:disable-next Metrics/MethodLength -- one method builds the whole definition
            def failure_definition(raise_node)
              scope = Compiler::ASTIR::BareRubyAST::ScopeNode.new(span: nil)
              self_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: :self)
              self_variable.type = :Object
              scope.variables.insert_before(self_variable)
              return_variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
              return_variable.type = :never
              scope.variables.insert_before(return_variable)
              scope.body.insert_before(raise_node)
              name = raise_node.exception_class
              attributes = { span: nil, name:, kind: :failure, function: nil, namespace: nil, forwarding: false }
              definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(**attributes, return_variable:)
              definition.body.insert_before(scope)
              definition
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- an exception cannot be routed until panic and re-raise are distinguished
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- keep the current exception and the active handling period separate
            def raise_classes(classes, source:)
              return unless @completions.last

              classes.each do |exception_class, origin|
                origin ||= :new
                if origin == :current && exception_class == :current
                  current = @handled.rassoc(true)&.first
                  exception_class = current || :current
                  origin = :new if current.nil? && @handled.any?
                end
                if @handled.any?
                  next if origin == :new
                  next if origin == :unknown && @handled.none? do |handled_class, _|
                    [exception_class, :current].include?(handled_class)
                  end
                end

                completion = Completion.new(kind: :exception, source:, target: nil, type: nil,
                                            table: @current_types.dup, exception_class:,
                                            exception_origin: origin, handled: @handled.dup)
                route_completion(completion)
              end
              nil
            end

            def widen_raised(owner, classes)
              raised = @raised[owner] ||= []
              added = classes.uniq - raised
              return if added.empty?

              raised.concat(added)
              @changed = true
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method picks the class a raise creates or raises by the types of its arguments and binds the message to initialize
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method picks the class a raise creates or raises by the types of its arguments and binds the message to initialize
            def infer_raise_exception(node)
              argument_types = infer_arguments(node)
              types = argument_types.values
              nilable = types.first&.end_with?("?")
              types = [non_nil_type(types.first), *types.drop(1)] if nilable
              first_type = types.first.to_s
              class_name = first_type.delete_prefix("#<Class:").delete_suffix(">").to_sym
              message_types = types == [:String] ? types : types.drop(1)
              node.exception_class =
                if types == [:String] then :RuntimeError
                elsif first_type.start_with?("#<Class:") && ancestors(class_name).include?(:Exception) &&
                      [[], [:String], [:String?], [:nil]].include?(message_types)
                  class_name
                end
              if node.exception_class
                message_arguments = message_types.map { [nil, it] }
                rows = lookup_method(node.exception_class, :initialize)
                node.callee, parameters = resolve_call(node.exception_class, rows, message_arguments, nil)
                failure = failure_class(rows, node.callee, parameters) if rows
                @mismatched_callees << [node, :callee] if failure == :ArgumentError
                argument_types.keys.last.parameter = parameters.first if parameters && message_arguments.any?
                if parameters
                  nil_path_rows = place_nil_argument_paths(node, rows, node.exception_class, message_types)
                  raise_classes([node.callee, *nil_path_rows].compact.flat_map { @raised.fetch(it, []) }, source: node)
                end
              end
              instance_name = class_of(non_nil_type(types.first)) if types.size == 1
              classes =
                if node.exception_class then [node.exception_class]
                elsif types.empty? then [:current]
                elsif instance_name && ancestors(instance_name).include?(:Exception) then [instance_name]
                else []
                end
              classes = [] if failure
              origin = if node.exception_class then :new
                       elsif types.empty? then :current
                       else :unknown
                       end
              raise_classes(classes.map { [it, origin] }, source: node)
              type_error = classes.empty? && argument_types.values.all? { it && it != :never }
              node.failure_class = failure || (:TypeError if type_error)
              node.nil_failure_class = (:TypeError if nilable)
              nil_failure = nilable || nil_path_rows&.include?(nil)
              raise_failures([:TypeError], source: node) if nil_failure && classes.any?
              fail_with([:RuntimeError], node:) if types.empty? && @handled.rassoc(true).nil?
              :never
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the array in the self around it and reads or widens its element type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the array in the self around it and reads or widens its element type
            def infer_primitive_call(primitive_call)
              return :"Int#{INT_WIDTH}" if %i[pointer_size array_length].include?(primitive_call.name)
              return unless %i[array_element array_store].include?(primitive_call.name)

              scope = primitive_call.parent
              until scope.is_a?(Compiler::ASTIR::BareRubyAST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              end
              array_type = scope.variables.after.type
              argument_types = infer_arguments(primitive_call)
              raise_failures([:TypeError], source: primitive_call) if argument_types.values.first&.end_with?("?")
              array = array_type?(array_type)
              if primitive_call.name == :array_element
                element_type = array_element_type(array_type) if array
                return element_type && least_upper_bound(element_type, :nil)
              end

              value_type = argument_types.values.last
              widen_array_elements(array_type, value_type == :never ? :nil : value_type) if array
              raise_failures(%i[IndexError RangeError], source: primitive_call)
              value_type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method clears the paths and then places one for each set of nil arguments
            def place_nil_argument_paths(node, rows, self_type, positional_types)
              node.nil_argument_paths.after.delete until node.nil_argument_paths.after.terminal?
              return [] unless node.callee&.kind == :native_def

              nilable = positional_types.each_index.select { positional_types[it]&.end_with?("?") }
              selected = []
              (1..nilable.size).flat_map { nilable.combination(it).to_a }.each do |nil_arguments|
                types = positional_types.dup
                nil_arguments.each { types[it] = :nil }
                row = select_row(rows, self_type, types)
                node.nil_argument_paths.insert_before(
                  Compiler::ASTIR::BareRubyAST::NilArgumentPathNode.new(span: node.span, nil_arguments:, callee: row)
                )
                selected << row
              end
              selected
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method writes the to_s of the value and of its nil path as a call writes its callee and nil_callee
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method writes the to_s of the value and of its nil path as a call writes its callee and nil_callee
            def infer_embedded_statements(embedded)
              type = infer_statements(embedded.body)
              embedded.type = type
              value_type = type&.end_with?("?") ? non_nil_type(type) : type
              string = value_type && [value_type, *ancestors(class_of(value_type))].include?(:String)
              rows = lookup_method(value_type, :to_s) if value_type && !string
              embedded.callee, parameters = resolve_call(value_type, rows, [], nil)
              nil_rows = lookup_method(:nil, :to_s) if type&.end_with?("?")
              embedded.nil_callee, nil_parameters = resolve_call(:nil, nil_rows, [], nil)
              @mismatched_callees << [embedded, :callee] if embedded.callee && !parameters
              @mismatched_callees << [embedded, :nil_callee] if embedded.nil_callee && !nil_parameters
              accepted = [(embedded.callee if parameters), (embedded.nil_callee if nil_parameters)].compact
              raise_classes(accepted.flat_map { @raised.fetch(it, []) }, source: embedded)
              accepted.each { propagate_transfers(embedded, it) }
              failures = []
              if value_type && value_type != :never
                embedded.failure_class = (failure_class(rows, embedded.callee, parameters) unless string)
                failures << embedded.failure_class
              end
              if type&.end_with?("?")
                embedded.nil_failure_class = failure_class(nil_rows, embedded.nil_callee, nil_parameters)
                failures << embedded.nil_failure_class
              end
              raise_failures(failures.compact.uniq, source: embedded) if failures.include?(nil)
              type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the method a yield is in, records the arguments in the literals that method was given and returns their type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the method a yield is in, records the arguments in the literals that method was given and returns their type
            def infer_yield(yield_node)
              argument_types = infer_arguments(yield_node)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              method_definition = yield_node.parent
              method_definition = method_definition.parent until method_definition.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
              members = yielded_members(method_definition)
              yield_node.callees = callees(members)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              raise_classes(accepted.flat_map { @raised.fetch(it, []) }, source: yield_node)
              accepted.each { propagate_transfers(yield_node, it) }
              failures = [(:ArgumentError if accepted.size < members.size)]
              failures << :LocalJumpError if @block_types[method_definition]&.end_with?("?")
              raise_failures(failures.compact, source: yield_node) if accepted.any?
              return :never if @block_keys.fetch(method_definition, []).empty?
              return unless proc_type?(@block_types[method_definition])

              # A yield has no way to pass a block.
              record_invocation(members, arguments, :nil)
              invoked_type(members, arguments)
            end

            def yielded_members(method_definition)
              block_type = @block_types[method_definition]
              block_key = @block_keys.fetch(method_definition, [])
              return [] if block_key.empty? || !proc_type?(block_type)

              return proc_members(non_nil_type(block_type)) unless block_key.size == 2

              passed_members(method_definition, block_key.last)
            end

            def passed_members(method_definition, return_signature)
              procs = @passed_procs[method_definition]
              procs = procs.select { proc_signature(proc_parts(it).last) == return_signature }
              procs.flat_map { proc_members(it) }.uniq
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- block exit tables need the same parameter bindings as the body
            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity -- separate exits that are consumed by the block from transfers that leave it
            def infer_block(block, deferred)
              variables = []
              [block.positional_parameters, block.keyword_parameters, block.block_parameter].each do |terminal_node|
                parameter = terminal_node.after
                until parameter.terminal?
                  variables << parameter.variable
                  parameter = parameter.after
                end
              end
              entry = @current_types
              @current_types = merge_tables([entry, @loop_tables[block]].compact)
              variables.each { @current_types[it] = it.type }
              bind_block_parameters(block, @invocations.fetch(block, []))
              @deferred_blocks << block if deferred
              handled = @handled
              @handled = []
              body_type, exits = collect_completions { infer_statements(block.body.after.body) }
              @handled = handled
              exceptions, transfers = exits.partition { it.kind == :exception }
              widen_raised(block, exceptions.map { [it.exception_class, it.exception_origin] })
              local, outgoing = transfers.partition { it.target.equal?(block) || it.target.equal?(block.body.after) }
              @deferred_blocks.pop if deferred
              breaks, following = local.partition { it.kind == :break && !lambda_literal?(block) }
              transfers = (outgoing + breaks).reject { it.kind == :pending }.map do |completion|
                filtered = completion.with(table: completion.table.reject { |variable, type| entry[variable] == type })
                @transfers.fetch(:origins)[filtered] = @transfers.fetch(:origins).fetch(completion, [])
                filtered
              end
              record_transfers(block, transfers)
              following.each { widen(block.return_variable, it.type) }
              widen(block.return_variable, body_type)
              end_tables = following.map { without_block_variables(it.table, block) }
              end_tables << without_block_variables(@current_types, block) unless body_type == :never
              join_loop_table(block, end_tables)
              break_tables = breaks.map { without_block_variables(it.table, block) }
              @current_types = merge_tables([entry, @loop_tables[block], *break_tables].compact)
              nil
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop walks every sub code block of the body outside nested methods and lambdas
            def retarget_returns(block, node)
              node.sub_code_blocks.each_value do |terminal_node|
                child = terminal_node.after
                until child.terminal?
                  if child.is_a?(Compiler::ASTIR::BareRubyAST::ReturnNode) && !inside?(child.target, block)
                    child.target = block
                  end
                  unless child in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode | Compiler::ASTIR::BareRubyAST::LambdaNode
                    retarget_returns(block, child)
                  end
                  child = child.after
                end
              end
              nil
            end

            def inside?(node, block)
              node = node.parent until node.nil? || node.equal?(block)
              !node.nil?
            end

            def infer_lambda(lambda_node)
              type = proc_type(lambda_node)
              infer_block(lambda_node, true)
              type
            end

            def without_block_variables(table, block)
              table.reject { |variable, _| variable.parent.equal?(block.body.after) }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method binds every yield to the parameters by the rule of the literal and then infers the default values the yields leave out
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method binds every yield to the parameters by the rule of the literal and then infers the default values the yields leave out
            def bind_block_parameters(block, invocations)
              positional_parameters = []
              parameter = block.positional_parameters.after
              until parameter.terminal?
                positional_parameters << parameter
                parameter = parameter.after
              end
              keyword_parameters = []
              parameter = block.keyword_parameters.after
              until parameter.terminal?
                keyword_parameters << parameter
                parameter = parameter.after
              end
              parameters = [*positional_parameters, *keyword_parameters]
              block_parameter = block.block_parameter.after
              passed = []
              defaulted = invocations.flat_map do |arguments, block_type|
                names = arguments.map(&:first)
                next [] unless accepts_arguments?(block, names)

                passed << [block_parameter.variable, block_type] unless block_parameter.terminal?
                if splats?(block, arguments)
                  array_type = arguments.first.last
                  passed.concat(positional_parameters.map { [it.variable, array_element_type(array_type)] })
                  passed << [positional_parameters.first.variable, :nil] if array_type.end_with?("?")
                  variables = []
                else
                  variables = bind_arguments(block, names)
                end
                passed.concat(variables.zip(arguments.map(&:last)).select(&:first))
                missing = parameters.reject { |candidate| variables.any? { it.equal?(candidate.variable) } }
                missing.each { widen(it.variable, :nil) if it.value.after.terminal? }
                missing.reject { it.value.after.terminal? }
              end
              passed_types = {}.compare_by_identity
              passed.each do |variable, type|
                passed_types[variable] = least_upper_bound(passed_types[variable], type)
                widen(variable, type)
              end
              [*parameters, *(block_parameter unless block_parameter.terminal?)].each do |parameter|
                @current_types[parameter.variable] = parameter.variable.type
              end
              omitted = parameters.select { |candidate| defaulted.any? { it.equal?(candidate) } }
              omitted.each do |candidate|
                variable = candidate.variable
                passed_table = @current_types.dup
                passed_table[variable] = passed_types[variable]
                @current_types[variable] = :nil
                type = infer_statements(candidate.value)
                value_type = type == :never ? :nil : type
                widen(variable, value_type)
                @current_types[variable] = value_type
                @current_types = merge_tables([@current_types, passed_table]) if passed_types.key?(variable)
              end
              nil
            end

            def splats?(block, arguments)
              return false if lambda_literal?(block) || arguments.size != 1 || arguments.first.first

              parameter = block.positional_parameters.after
              count = 0
              until parameter.terminal?
                count += 1
                parameter = parameter.after
              end
              (count >= 2 || block.trailing_comma) && array_type?(arguments.first.last)
            end

            def infer_arguments(node)
              types = {}.compare_by_identity
              argument = node.arguments.after
              until argument.terminal?
                types[argument] = infer_statements(argument.value)
                argument = argument.after
              end
              types
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds, binds and infers the method a call reaches
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds, binds and infers the method a call reaches
            def resolve_call(self_type, rows, arguments, block_type)
              names = arguments.map(&:first)
              return [rows.last, nil] if rows&.none? { accepts_arguments?(@templates.fetch(it, it), names) }
              return [rows.last, bind_arguments(rows.last, names)] if rows&.first&.kind == :builtin_def

              key = instance_key(self_type, arguments)
              receives_block = rows && !rows.first.block_parameter.after.terminal?
              passed_type = block_type || :nil
              key = [*key, block_key(self_type, rows.first, passed_type)] if key && receives_block
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              callee =
                if rows&.first&.kind == :native_def then select_row(rows, self_type, positional_types)
                elsif rows && key then instance_for(rows.first, key)
                end
              return unless callee

              parameters = bind_arguments(callee, names)
              bound_types = parameters.zip(arguments.map(&:last)).select(&:first)
              if receives_block
                bound_types << [callee.block_parameter.after.variable, passed_type]
                widen_block_type(callee, passed_type)
              end
              infer_method(callee, self_type, bound_types) if %i[def attr_reader attr_writer].include?(callee.kind)
              [callee, parameters]
            end

            def block_key(self_type, method_definition, block_type)
              return [] if block_type == :nil
              return [nil, nil] unless proc_type?(block_type)

              base = non_nil_type(block_type)
              strict = proc_members(base).any? { lambda_literal?(it) || !it.keyword_parameters.after.terminal? }
              return [proc_origins(block_type)] if strict || keeps_block?(self_type, method_definition)

              parameter_types, _keyword_types, return_type = proc_parts(base)
              [parameter_types.size, proc_signature(return_type)]
            end

            # The name alone does not decide, because & and super can pass the block on to a method that stores it.
            # A super alone does not decide either, because the class of the receiver decides which method it reaches.
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity -- one method checks each way a block outlives the call and follows super to the next method
            def keeps_block?(self_type, method_definition)
              return true if method_definition in { kind: :builtin_def, name: :proc | :lambda }

              parameter = method_definition.block_parameter.after
              return false if parameter.terminal?
              return true if parameter.variable.name
              return true if reads_variable?(method_definition.body.after, parameter.variable)
              return false unless inherits_block?(method_definition)

              name = method_definition.name
              owner, = @definitions.find { |_, entry| entry[:methods][name]&.any? { it.equal?(method_definition) } }
              rows = lookup_method(self_type, name, after: owner)
              !rows.nil? && keeps_block?(self_type, rows.first)
            end

            def inherits_block?(node)
              return true if node.is_a?(Compiler::ASTIR::BareRubyAST::SuperNode) && node.block.after.terminal?

              node.sub_code_blocks.each_value.any? do |terminal_node|
                child = terminal_node.after
                until child.terminal? ||
                      (!child.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode) && inherits_block?(child))
                  child = child.after
                end
                !child.terminal?
              end
            end

            def reads_variable?(node, variable)
              return true if node in Compiler::ASTIR::BareRubyAST::LocalVariableReadNode[variable: ^variable]

              node.sub_code_blocks.each_value.any? do |terminal_node|
                child = terminal_node.after
                child = child.after until child.terminal? || reads_variable?(child, variable)
                !child.terminal?
              end
            end

            def callee_type(callee, block_type, literal_type)
              case callee
              in { kind: :builtin_def, name: :proc } then proc_type?(block_type) ? non_nil_type(block_type) : :never
              in { kind: :builtin_def, name: :lambda } then literal_type || :never
              else callee.return_variable.type
              end
            end

            def widen_block_type(method_definition, type_name)
              record_passed_proc(method_definition, non_nil_type(type_name)) if proc_type?(type_name)
              type = least_upper_bound(@block_types[method_definition], type_name)
              return if @block_types.key?(method_definition) && type == @block_types[method_definition]

              @block_types[method_definition] = type
              @changed = true
              nil
            end

            def record_passed_proc(method_definition, type_name)
              return if @passed_procs[method_definition].include?(type_name)

              @passed_procs[method_definition] << type_name
              @changed = true
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method builds the receiver, positional and keyword parts of a tuple
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method builds the receiver, positional and keyword parts of a tuple
            def instance_key(self_type, arguments)
              types = [self_type, *arguments.map(&:last)]
              return if types.include?(nil)

              elements = []
              types.each do |type_name|
                value_type = type_name.end_with?("?") ? non_nil_type(type_name) : type_name
                next elements << proc_origins(value_type) if proc_type?(value_type)
                next elements << [:Array, array_numbers(value_type)] if array_type?(value_type)
                next elements << value_type unless class_of(value_type) == :Integer

                elements << (value_type[0] == "U" ? :UInt : :Int)
              end
              self_element = elements.shift
              keyword_elements, positional_elements = arguments.map(&:first).zip(elements).partition(&:first)
              [self_element, positional_elements.map(&:last), keyword_elements.sort]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds or makes the method definition of a tuple and records the block part of the tuple
            def instance_for(method_definition, key)
              instances = @instances[method_definition] ||= {}
              return instances[key] if instances.key?(key)

              template = @templates[method_definition] ||= method_definition.duplicate
              instance = instances.empty? ? method_definition : template.duplicate
              instances.values.last.insert_after(instance) unless instances.empty?
              expand_forwarding(instance, key) if instance.forwarding
              @block_keys[instance] = key[3] if key.size > 3
              @instance_keys[instance] = key
              instances[key] = instance
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method adds the parameters and then the arguments
            def expand_forwarding(method_definition, key)
              declared_count = 0
              parameter = method_definition.positional_parameters.after
              until parameter.terminal?
                declared_count += 1
                parameter = parameter.after
              end
              names = Array.new([key[1].size - declared_count, 0].max) + key[2].map(&:first)
              variables = names.map { Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: it) }
              names.zip(variables) do |name, variable|
                method_definition.body.after.variables.insert_before(variable)
                chain = name ? method_definition.keyword_parameters : method_definition.positional_parameters
                chain.insert_before(Compiler::ASTIR::BareRubyAST::ParameterNode.new(span: nil, variable:))
              end
              forwarding_calls(method_definition.body.after).each do |call|
                names.zip(variables) do |name, variable|
                  argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span: call.span, name:)
                  read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span: call.span, variable:)
                  argument.value.insert_before(read)
                  call.arguments.insert_before(argument)
                end
              end
              nil
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop walks every sub code block of the subtree outside nested methods
            def forwarding_calls(node)
              calls = []
              node.sub_code_blocks.each_value do |terminal_node|
                child = terminal_node.after
                until child.terminal?
                  calls << child if child in Compiler::ASTIR::BareRubyAST::CallNode[forwarding: true] |
                                             Compiler::ASTIR::BareRubyAST::SuperNode[forwarding: true] |
                                             Compiler::ASTIR::BareRubyAST::NewInstanceNode[forwarding: true] |
                                             Compiler::ASTIR::BareRubyAST::ProcCallNode[forwarding: true] |
                                             Compiler::ASTIR::BareRubyAST::RaiseExceptionNode[forwarding: true]
                  unless child.is_a?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                    calls.concat(forwarding_calls(child))
                  end
                  child = child.after
                end
              end
              calls
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method binds the positional and then the keyword arguments
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method binds the positional and then the keyword arguments
            def bind_arguments(callee, names)
              parameters = []
              parameter = callee.positional_parameters.after
              until parameter.terminal?
                parameters << parameter
                parameter = parameter.after
              end
              optional_count = names.count(nil) - parameters.count { it.value.after.terminal? }
              bound_parameters = parameters.reject do |candidate|
                next false if candidate.value.after.terminal?

                optional_count -= 1
                optional_count.negative?
              end
              variables = []
              names.each do |name|
                next variables << bound_parameters.shift&.variable unless name

                parameter = callee.keyword_parameters.after
                parameter = parameter.after until parameter.terminal? || parameter.variable.name == name
                variables << (parameter.variable unless parameter.terminal?)
              end
              variables
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method widens self and each parameter before the body
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method widens self and each parameter before the body
            def infer_method(method_definition, self_type, bound_types)
              scope = method_definition.body.after
              widen(scope.variables.after, self_type)
              bound_types.each { |parameter, type| widen(parameter, type) }
              return if @inferred.key?(method_definition)

              @inferred[method_definition] = true
              parameters = []
              literal_keywords = []
              [method_definition.positional_parameters, method_definition.keyword_parameters,
               method_definition.block_parameter].each do |terminal_node|
                keyword = terminal_node.equal?(method_definition.keyword_parameters)
                parameter = terminal_node.after
                until parameter.terminal?
                  value = parameter.value.after
                  literal_keywords << parameter if keyword && LITERALS.include?(value.class) && value.after.terminal?
                  parameters << parameter
                  parameter = parameter.after
                end
              end
              handled = @handled
              @handled = []
              _, raised = collect_completions do
                # Not in the order of the parameters, since a super in a default value passes the keywords whose
                # default values are literals with their values, as in Ruby.
                omitted = (literal_keywords | parameters).reject do |candidate|
                  candidate.value.after.terminal? || bound_types.any? { it.first.equal?(candidate.variable) }
                end
                with_current_types([scope.variables.after, *(parameters - omitted).map(&:variable)]) do
                  omitted.each do |parameter|
                    type = infer_statements(parameter.value)
                    value_type = type == :never ? :nil : type
                    @current_types[parameter.variable] = value_type
                    widen(parameter.variable, value_type)
                  end
                  widen(method_definition.return_variable, infer_statements(scope.body))
                end
              end
              @handled = handled
              returns, exceptions = raised.partition { it.kind == :return && it.target.equal?(method_definition) }
              returns.each { widen(method_definition.return_variable, it.type) }
              raises = exceptions.select { it.kind == :exception }.map { [it.exception_class, it.exception_origin] }
              widen_raised(method_definition, raises)
              record_transfers(method_definition, exceptions.reject { %i[exception pending].include?(it.kind) })
              nil
            end

            def lookup_method(type_name, name, after: nil)
              owners = ancestors(class_of(type_name))
              owners = owners.drop(owners.index(after) + 1) if after
              rows = owners.filter_map { @definitions[it][:methods][name] }.first
              rows unless rows&.first&.kind == :undef_method
            end

            # rubocop:disable-next Metrics/MethodLength -- one loop applies the insertion rule of the search order to every include
            def ancestors(class_name)
              entry = @definitions[class_name]
              return [] unless entry

              list = [class_name]
              entry[:includes].each do |included|
                position = 1
                ancestors(included).each do |ancestor|
                  index = list.index(ancestor)
                  if index.nil?
                    list.insert(position, ancestor)
                    position += 1
                  elsif index >= position
                    position = index + 1
                  end
                end
              end
              list
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method grades every row by the rules of the row selection
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method grades every row by the rules of the row selection
            def select_row(rows, self_type, argument_types)
              grades = {}.compare_by_identity
              rows.each do |row|
                declared = []
                parameter = row.positional_parameters.after
                until parameter.terminal?
                  declared << parameter.variable.type
                  parameter = parameter.after
                end
                next unless declared.size == argument_types.size

                self_declared = row.body.after.variables.after.type
                pairs = (self_declared ? [[self_type, self_declared]] : []) + argument_types.zip(declared)
                row_grades = []
                pairs.each do |actual_type, expected|
                  actual = actual_type&.end_with?("?") ? non_nil_type(actual_type) : actual_type
                  integers = class_of(actual) == :Integer && class_of(expected) == :Integer && actual[0] == expected[0]
                  widening = (expected[/\d+/].to_i - actual[/\d+/].to_i if integers)
                  distance = ancestors(class_of(actual)).index(expected)
                  grade =
                    if actual == expected then [0, 0]
                    elsif widening&.positive? then [1, widening]
                    elsif distance then [2, distance]
                    end
                  row_grades << grade if grade
                end
                grades[row] = row_grades if row_grades.size == pairs.size
              end
              best = grades.reject do |_, own|
                grades.any? { |_, other| other != own && other.zip(own).all? { (it.first <=> it.last) <= 0 } }
              end
              best.size == 1 ? best.keys.first : grades.keys.last
            end

            def class_of(type_name)
              case type_name
              in :Int8 | :Int16 | :Int32 | :Int64 | :UInt8 | :UInt16 | :UInt32 | :UInt64 then :Integer
              in :nil then :NilClass
              else type_name.to_s[/\A[^\[{]*/].to_sym
              end
            end

            def integer_type(value) = value.bit_length < 32 ? :Int32 : :Int64

            def non_nil_type(type_name)
              case type_name
              in nil then nil
              in :nil then :never
              else type_name.to_s.delete_suffix("?").to_sym
              end
            end

            def falsy_type(type_name)
              case type_name
              in nil | :nil | :Bool | :Bool? then type_name
              else type_name.end_with?("?") ? :nil : :never
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method merges nil, T? and the integer widths
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method merges nil, T? and the integer widths
            def least_upper_bound(type_name, other)
              return other if type_name.nil? || type_name == :never
              return type_name if other.nil? || other == :never || type_name == other

              left, right = [type_name, other].map { it.to_s.delete_suffix("?").to_sym }
              upper =
                if left == :nil || left == right then right
                elsif right == :nil then left
                elsif proc_type?(left) && proc_type?(right)
                  :"Proc{#{(proc_members(left) | proc_members(right)).map { @proc_numbers[it] }.sort.join(",")}}"
                elsif array_type?(left) && array_type?(right)
                  union = :"Array{#{(array_numbers(left) | array_numbers(right)).sort.join(",")}}"
                  share_array_element_types(union)
                  union
                else
                  chains = [%i[Int8 Int16 Int32 Int64], %i[UInt8 UInt16 UInt32 UInt64]]
                  chain = chains.find { it.include?(left) && it.include?(right) }
                  chain[[chain.index(left), chain.index(right)].max] if chain
                end
              raise Compiler::Error, "no least upper bound of #{type_name} and #{other}" unless upper
              return upper unless [type_name, other].any? { it == :nil || it.end_with?("?") }

              :"#{upper}?"
            end

            def widen(variable_definition, type_name)
              type = least_upper_bound(variable_definition.type, type_name)
              return if type.nil? || type == variable_definition.type

              variable_definition.type = type
              @changed = true
              nil
            end
          end
        end
      end
    end
  end
end

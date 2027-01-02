# frozen_string_literal: true

require_relative "../../../pass"
require_relative "failure_placer"
require_relative "rescue_variable_separator"
require_relative "unused_copy_remover"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class InferTypes
          # TypeInferrer stays one class instead of one per kind of node, so it grows with each kind of node it infers.
          class TypeInferrer # rubocop:disable Metrics/ClassLength
            INT_WIDTH = 32
            INT_NAMES = { Int: :"Int#{INT_WIDTH}", Byte: :UInt8, Int?: :"Int#{INT_WIDTH}?", Byte?: :UInt8? }.freeze
            IMMEDIATE_LITERALS = [
              AST::IntegerNode, AST::FloatNode, AST::SymbolNode, AST::TrueNode,
              AST::FalseNode, AST::NilNode
            ].freeze
            # A literal makes these without initialize, and they have no instance variables.
            VALUE_CLASSES = %i[String Symbol Float Bool].freeze
            # The top level is an Object that ran no initialize.
            UNCONSTRUCTED_CLASSES = [:Object, *VALUE_CLASSES].freeze
            # Ruby creates these exceptions without initialize when an expression that is not a raise fails.
            UNINITIALIZED_EXCEPTIONS = %i[NameError NoMethodError].freeze
            # The key of a mark in the table of types. Every path to a point with the mark has called code whose type is
            # still undecided. Such code calls itself on its way to any value, so what follows the call may never run.
            PENDING_CALL = :pending_call
            Completion = Data.define(:kind, :source, :target, :type, :table,
                                     :exception_class, :exception_origin, :handled, :reached, :earlier_run) do
              def initialize(reached: true, earlier_run: false, **) = super
            end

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
              @restarts = {}.compare_by_identity
              @subject_types = {}.compare_by_identity
              @constant_types = {}
              @storage_types = {}
              @member_names = Hash.new { |names, type| names[type] = [] }
              @constructed = {}
              @unassigned_reads = {}.compare_by_identity
              @initialize_entries = {}.compare_by_identity
              @initialize_exits = {}.compare_by_identity
              @methods = []
              @self_variable = nil
              @writes = {}.compare_by_identity
              @writers = []
              @class_variable_types = {}
              @block_keys = {}.compare_by_identity
              @proc_literals = []
              @proc_numbers = {}.compare_by_identity
              @invocations = {}.compare_by_identity
              @block_types = {}.compare_by_identity
              @default_ends = {}.compare_by_identity
              @returning_defaults = {}.compare_by_identity
              @passed_procs = Hash.new { |procs, method_definition| procs[method_definition] = [] }.compare_by_identity
              @rewritten = {}.compare_by_identity
              @assigned = {}.compare_by_identity
              @deferred_blocks = []
              @mismatched_callees = []
              @instance_keys = {}.compare_by_identity
              @array_sites = {}
              @array_spans = []
              @array_element_types = {}
              @raised = {}.compare_by_identity
              @raisers = {}.compare_by_identity
              @failures = {}
              @failing_nodes = {}.compare_by_identity
              @failed_classes = []
              @completions = []
              @ensure_templates = {}.compare_by_identity
              @ensure_copies = {}.compare_by_identity
              @ensure_sources = {}.compare_by_identity
              @rescue_templates = {}.compare_by_identity
              @rescue_copies = {}.compare_by_identity
              @handled = []
              @transfers = { summaries: {}.compare_by_identity, origins: {}.compare_by_identity,
                             blocks: {}.compare_by_identity, outer_types: {}.compare_by_identity }
              @outer_variables = {}
              @transfers_changed = false
              @accumulates_transfers = false
              @runs = {}.compare_by_identity
              @stopped_operands = false
              @settled = false
              @pending_types = false
              @stopping = []
              @halting = {}.compare_by_identity
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one loop infers every program again until no type changes
            def infer
              resolve_native_types
              collect_native_raises
              RescueVariableSeparator.new(@root).separate
              earlier_summaries = []
              loop do
                @changed = false
                @transfers_changed = false
                @inferred = {}.compare_by_identity
                @mismatched_callees.clear
                @transfers.fetch(:origins).clear
                @raisers.clear
                @ensure_sources.clear
                @failed_classes.clear
                @failing_nodes.clear
                @pending_types = false
                @stopping.clear
                @root.programs.each { infer_program(it) }
                infer_failures
                settle_stopped_calls
                finalize_types unless @changed || @transfers_changed
                break unless @changed || @transfers_changed

                earlier_summaries.clear if @changed
                accumulate_repeated_transfers(earlier_summaries)
              end
              FailurePlacer.new(@root, @failures.slice(*@failed_classes), @failing_nodes).place
              copies = [@instances, @rescue_copies, @ensure_copies]
              UnusedCopyRemover.new(@root, @inferred, copies, @mismatched_callees, @ensure_sources).remove
            end

            private

            # An operand that never completes gives a parameter no value, which may leave the type of a call undecided.
            # A call in a cycle has no type either until a later round finds it, so the calls that never complete are
            # told from the others after every other type is known. The same holds for a method that calls itself on
            # every path but those that raise.
            def settle_stopped_calls
              return if @changed || @transfers_changed
              return @stopping.each { widen(it.return_variable, :never) } if @settled
              return unless @stopped_operands || @pending_types

              @settled = true
              @changed = true
              nil
            end

            def settled_type(type, operand_types, fails: false)
              stopped = operand_types.include?(:never)
              @stopped_operands ||= stopped
              type ||= :never if @settled && (stopped || fails)
              mark_pending(@current_types, type)
              type
            end

            # A method or a block without a type never returns. It stops where a path that calls no code without a type
            # leaves it, and a path without an end, like a retry, also stops it. Where every path calls such code first,
            # nothing but the calls themselves ends it, and its type stays undecided.
            def note_stop(definition, ends, exits)
              return unless definition.return_variable.type.nil?

              @pending_types = true
              return if ends.any? { !it.key?(PENDING_CALL) }

              stops = exits.any? { it.kind != :pending && !it.table.key?(PENDING_CALL) } || @halting.key?(definition)
              @stopping << definition if stops
              nil
            end

            # The path to this point goes on forever or ends the program, so no exit tells that it leaves the code.
            def note_halt
              return if !@settled || @current_types.key?(PENDING_CALL) || @halting.key?(@writers.last)

              @halting[@writers.last] = true
              @changed = true
              nil
            end

            # An exit of code without a type may come after a call of the code itself.
            def mark_pending(table, type)
              table[PENDING_CALL] = :assigned if @settled && type.nil?
              table
            end

            # Where blocks and methods call one another in a cycle, a transfer recorded with an earlier type goes around
            # it forever. Summaries that come back while no type changes tell that this happens, and from then on they
            # only grow. They do not grow from the start, because a transfer that a later round finds unreachable would
            # stay in them.
            def accumulate_repeated_transfers(earlier_summaries)
              summaries = @transfers.fetch_values(:summaries, :outer_types)
              @accumulates_transfers ||= earlier_summaries.include?(summaries)
              earlier_summaries << summaries.map(&:dup)
              nil
            end

            # The C++ source of a class defines the function of every row, so a row that another definition replaced
            # takes its types too.
            def resolve_native_types
              native_rows(@root).each do |row|
                classes = lexical_classes(row)
                row.body_scope.variables.each { it.type = native_type(it.type, classes) }
              end
              nil
            end

            def native_rows(node)
              return [node] if node in AST::MethodDefinitionNode[kind: :native_def]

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

            def collect_native_raises
              rows = @definitions.values.flat_map { it[:methods].values.flatten }.select { it.kind == :native_def }
              rows.each do |row|
                classes = row.raises.map { AST::TypeName.class_of_singleton(infer_node(it)) }
                widen_raised(row, classes.map { [it, :unknown, nil] })
              end
              nil
            end

            # A return at the top level ends only its file, so the program that requires the file goes on.
            def infer_program(program)
              scope = program.scope.after
              @writers << program
              type, completions = collect_completions do
                with_current_types([scope.variables.after]) { infer_statements(scope.body) }
              end
              @writers.pop
              @handled = []
              type == :never && completions.none? { it.kind == :return } ? :never : :nil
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
                node.ancestors = ancestors(opened_class(node)) if node.is_a?(AST::ClassNode)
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
              AST::TypeName.class_of_singleton(class_node.body_scope.variables.after.type)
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

              signatures = proc_parts(base).map do |parameter_types, keyword_types, return_type|
                names = [*parameter_types, return_type].map { final_type_name(it, [*visiting, base]) || :never }
                keywords = keyword_types.map { |name, type| [name, final_type_name(type, [*visiting, base]) || :never] }

                *parameter_names, return_name = names
                parameters = [*parameter_names, *keywords.map { |name, type| "#{name}: #{type}" }]
                "(#{parameters.join(", ")}) -> #{return_name}"
              end
              :"Proc[#{signatures.join(" | ")}]#{"?" if type_name.end_with?("?")}"
            end

            def proc_type(block)
              number = @proc_numbers[block] ||= (@proc_literals << block).size - 1
              :"Proc{#{number}}"
            end

            def proc_type?(type_name) = type_name&.start_with?("Proc{")

            def array_type(array)
              method_definition = array.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }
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
              widen_array_elements(type, :never) if array.elements.empty?
              array.elements.each do |element|
                element_type = infer_node(element)
                widen_array_elements(type, element_type == :never ? :nil : element_type)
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
                non_nil_type(type) == :Float && !terminal.before.is_a?(AST::FloatNode)
              end
            end

            def proc_members(type_name)
              type_name.to_s[/\{(.*)\}/, 1].split(",").map { @proc_literals[it.to_i] }
            end

            # Ruby keeps Procs of different parameters in one variable, so each number of positional parameters and set
            # of keywords has its own types. One list for every literal would name parameters that some do not have.
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method merges the positional and keyword parameters and the return values of the literals with the same parameters
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method merges the positional and keyword parameters and the return values of the literals with the same parameters
            def proc_parts(type_name)
              groups = proc_members(type_name).group_by do |literal|
                [literal.positional_parameters.count, literal.keyword_parameters.map { it.variable.name }.sort]
              end
              groups.sort_by(&:first).map do |(_count, names), literals|
                lists = literals.map { |literal| literal.positional_parameters.map { it.variable.type } }
                keyword_lists = literals.map do |literal|
                  literal.keyword_parameters.to_h { [it.variable.name, it.variable.type] }
                end
                parameter_types = lists.transpose.map do |types|
                  types.reduce { |left, right| least_upper_bound(left, right) }
                end
                keyword_types = names.map do |name|
                  [name, keyword_lists.map { it[name] }.reduce { |left, right| least_upper_bound(left, right) }]
                end
                return_types = literals.map { it.return_variable.type }
                [parameter_types, keyword_types, return_types.reduce { |left, right| least_upper_bound(left, right) }]
              end
            end

            def proc_signature(type_name, visiting = [])
              return [:Array, array_numbers(type_name)] if array_type?(type_name)
              return type_name unless proc_type?(type_name)

              base = non_nil_type(type_name)
              raise Compiler::Error, "a Proc type includes itself: #{base}" if visiting.include?(base)

              signatures = proc_parts(base).map do |parameter_types, keyword_types, return_type|
                [parameter_types.map { proc_signature(it, [*visiting, base]) },
                 keyword_types.map { |name, type| [name, proc_signature(type, [*visiting, base])] },
                 proc_signature(return_type, [*visiting, base])]
              end
              [:Proc, *signatures]
            end

            def proc_return_signature(type_name)
              return_types = proc_parts(type_name).map(&:last)
              proc_signature(return_types.reduce { |left, right| least_upper_bound(left, right) })
            end

            def callees(members) = members.sort_by { [it.span.path, it.span.start_offset] }

            def proc_origins(type_name)
              [:Proc, proc_members(non_nil_type(type_name)).map(&:span).uniq.sort_by { [it.path, it.start_offset] }]
            end

            def lambda_literal?(literal)
              return true if literal.is_a?(AST::LambdaNode)

              call = literal.parent
              (call in AST::CallNode | AST::SuperNode) &&
                (call.callee in { kind: :builtin_def, name: :lambda })
            end

            def accepts?(node, count)
              return true unless node.is_a?(AST::MethodDefinitionNode) || lambda_literal?(node)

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

            def invoked_type(members, arguments, argument_types)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              return :never if accepted.empty?

              type = settled_type(returned_type(accepted, arguments), argument_types.values)
              if type.nil?
                waiting = Completion.new(kind: :pending, source: nil, target: nil, type: nil,
                                         table: nil, exception_class: nil, exception_origin: nil, handled: nil)
                route_completion(waiting)
              end
              type
            end

            # The calls of a block share its return variable, but a call that a default value stops takes no value from
            # the body. The calls of blocks with different types keep the common type of the blocks, because the C++
            # source writes them as one expression.
            def returned_type(blocks, arguments)
              types = blocks.map { it.return_variable.type }
              types = blocks.map { stopped_type(it, arguments) } if types.compact.uniq.one?
              types.reduce { |left, right| least_upper_bound(left, right) }
            end

            # While the default value waits for a call without a type, so does the call of the block.
            def stopped_type(block, arguments)
              type = block.return_variable.type
              stop = stopping_parameter(block, arguments)
              return type if stop.nil? || run_parts(block, arguments).any? { @returning_defaults.key?(it) }

              :never if @default_ends[stop] == :never
            end

            def record_transfers(owner, completions, part: owner)
              summaries = @transfers.fetch(:summaries)
              recorded = summaries.fetch(part, [])
              transfers = completions.map { visible_transfer(it, owner) }.uniq
              transfers = recorded | transfers if @accumulates_transfers
              return if recorded == transfers

              summaries[part] = transfers
              @transfers_changed = true
              nil
            end

            # A jump that is never reached leaves no value in the variables.
            def visible_transfer(completion, owner)
              table = completion.reached ? visible_types(completion.table, owner) : {}
              [completion.with(table:), @transfers.fetch(:origins).fetch(completion, [])]
            end

            def visible_types(table, owner)
              table.reject { |key, _| key.is_a?(Symbol) || defined_inside?(key, owner) }
            end

            def defined_inside?(key, node) = key.is_a?(AST::VariableDefinitionNode) && key.inside?(node)

            # Records the types that the exits of the method or the block leave in the variables outside it. The key of
            # a table is :end for the end of a method and the row of @raised for an exception.
            def record_outer_types(part, tables)
              outer_types = @transfers.fetch(:outer_types)
              recorded = outer_types.fetch(part, {})
              tables = tables.reject { |_, table| table.empty? }
              tables = recorded.merge(tables) { |_, *same| merge_tables(same) } if @accumulates_transfers
              return if recorded == tables

              outer_types[part] = tables
              @transfers_changed = true
              nil
            end

            # Returns the table after the call when an exit of the callee leaves the types in the variables outside it.
            # The exit replaces the types that the variables had only when it is certain.
            def table_after(call, owner, types, certain: true)
              types.each_with_object(@current_types.dup) do |(key, type), table|
                key, type = outer_entry(key, type)
                origins = outer_origins(call, owner, key[:origins])
                next unless origins

                type = { **type, always: false }.freeze unless certain
                leave_outer_type(table, outer_variable(key[:variable], origins), type)
              end
            end

            def leave_outer_type(table, key, type)
              if key[:origins].any?
                table[key] = type[:always] ? type : add_outer_type(table[key], type)
              else
                known = table.fetch(key[:variable], :nil)
                table[key[:variable]] = type[:always] ? type[:type] : least_upper_bound(known, type[:type])
              end
              nil
            end

            def outer_entry(key, type)
              outer_variable?(key) ? [key, type] : [outer_variable(key, []), { type:, always: true }.freeze]
            end

            def outer_variable?(key) = key.is_a?(Hash)

            # Returns the key of a local variable outside the method that runs the block in the table of that method.
            # Each pair in origins is a method and the block it was given. The pairs tell the calls that the variable
            # belongs to. The same key is always the same object, because the tables compare their keys by identity.
            def outer_variable(variable, origins)
              key = { variable:, origins: }.freeze
              @outer_variables[key] ||= key
            end

            # The value under the key of an outer variable is the type that an exit of a block left in it. The value of
            # always is false where a path to this point may have left another type there.
            def add_outer_type(known, added)
              return { **added, always: false }.freeze unless known

              { **known, type: least_upper_bound(known[:type], added[:type]) }.freeze
            end

            # The callees may end after they dropped a return of a block or rescued an exception that the block raised.
            def merge_ends(call, callees)
              ends = callees.map { @transfers.fetch(:outer_types).fetch(it, {}).fetch(:end, {}) }
              return if ends.all?(&:empty?)

              tables = callees.zip(ends).map { |callee, types| table_after(call, callee, types, certain: false) }
              @current_types = merge_tables(tables)
              nil
            end

            # A block that the method runs again starts from the types that its earlier run left in the variables
            # outside the method. Where the run is certain, the way in which it ends tells the types after it.
            def restart_blocks(method_definition, blocks, certain: true)
              blocks.each do |block|
                given = [method_definition, block]
                left = @current_types.select { |key, _| outer_variable?(key) && key[:origins].include?(given) }
                left.each do |key, type|
                  certain ? @current_types.delete(key) : @current_types[key] = { **type, always: false }.freeze
                  origins = key[:origins] - [given]
                  note_restart(block, outer_variable(key[:variable], origins), type)
                end
              end
              nil
            end

            def note_restart(block, key, type)
              restarts = @restarts[block] ||= {}.compare_by_identity
              joined = add_outer_type(restarts[key], type)
              return if joined == restarts[key]

              restarts[key] = joined
              @changed = true
              nil
            end

            def start_table(block, entry)
              table = merge_tables([entry, @loop_tables[block]].compact)
              @restarts.fetch(block, {}).each { |key, type| leave_outer_type(table, key, type) }
              table
            end

            def propagate_transfers(call, owner, part: owner)
              note_run(owner)
              note_halt if @halting.key?(owner)
              @transfers.fetch(:summaries).fetch(part, []).each do |completion, origins|
                remaining = outer_origins(call, owner, origins)
                propagated = completion_at(call, completion, owner) if remaining
                next unless propagated

                @transfers.fetch(:origins)[propagated] = remaining
                route_completion(propagated)
              end
              nil
            end

            # The method, the block or the program around a call runs the callee.
            def note_run(callee)
              callees = @runs[@writers.last] ||= {}.compare_by_identity
              return if callees.key?(callee)

              callees[callee] = true
              @transfers_changed = true
              nil
            end

            # Returns the exit of the callee as an exit of the call, or nil when it never ends the code around the call.
            def completion_at(call, completion, owner)
              earlier_run = completion.earlier_run || ends_earlier_run?(completion, owner)
              return if earlier_run && !runs_inside?(@writers.last, completion.target)

              table = earlier_run ? joined_table(call, completion, owner) : table_after(call, owner, completion.table)
              table = mark_pending(table, owner.return_variable.type)
              completion.with(source: call, table:, earlier_run:)
            end

            # A block belongs to the run of the method or the lambda that made it. While a later run of the same method
            # or lambda is going on, only a block that is stored or passed to that run can end the earlier one.
            def ends_earlier_run?(completion, block)
              return false unless completion.kind == :return && completion.target && block.block_literal?

              types = stored_types + received_types(completion.target)
              types.any? { proc_type?(it) && proc_members(it).any? { |literal| literal.equal?(block) } }
            end

            def stored_types
              [*@storage_types.values, *@constant_types.values, *@class_variable_types.values,
               *@array_element_types.values.map { it[:type] }]
            end

            # The types of the values that a run of the method or the lambda has from the code outside it.
            def received_types(target)
              parameters = [*target.positional_parameters, *target.keyword_parameters, *target.block_parameter]
              method = target.is_a?(AST::MethodDefinitionNode)
              others = method ? [target.body_scope.self_variable] : outer_variables(target)
              (parameters.map(&:variable) + others).map(&:type)
            end

            def outer_variables(block)
              scopes = block.each_ancestor.take_while { !it.is_a?(AST::MethodDefinitionNode) }.grep(AST::ScopeNode)
              scopes.flat_map { it.variables.to_a }
            end

            # A return ends the runs between its block and its target, which are all inside the run of the target.
            def runs_inside?(code, target)
              reached = { target => true }.compare_by_identity
              waiting = [target]
              while (current = waiting.pop)
                callees = @runs.fetch(current, {}).keys.reject { reached.key?(it) }
                callees.each { reached[it] = true }
                waiting.concat(callees)
              end
              reached.key?(code)
            end

            # The run that the return ends and the run around the call have the same variables, and the table does not
            # tell which of the two runs assigned them. A return that reaches the run it ends leaves the variables as
            # the block of the call assigned them.
            def joined_table(call, completion, owner)
              returns = returns_of_block(call.sub_code_blocks[:block]&.first, completion.target)
              table = table_after(call, owner, completion.table, certain: false)
              merge_tables([table, *returns.map { table.merge(it.table) }])
            end

            def returns_of_block(block, target)
              return [] unless block.is_a?(AST::BlockNode)

              exits = parts_of(block).flat_map { @transfers.fetch(:summaries).fetch(it, []) }.map(&:first)
              exits.select { it.kind == :return && it.target.equal?(target) }
            end

            def parts_of(block) = [*block.positional_parameters, *block.keyword_parameters, block]

            # Returns the blocks that an exit comes from in the methods around the call, or nil when the call does not
            # pass the block that the exit comes from.
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- a shared yield summary must be filtered at the call that supplied the block
            # rubocop:disable-next Metrics/PerceivedComplexity -- retain the origin across forwarding and cleanup
            def outer_origins(call, owner, origins)
              # Keep the yielding method shared while selecting the paths of the supplied literal.
              bindings, remaining = origins.partition { |method, _| method.equal?(owner) }
              blocks = @transfers.fetch(:blocks).fetch(call, [])
              return unless bindings.all? { |_, block| blocks.include?(block) }

              if call.is_a?(AST::YieldNode) || (call.is_a?(AST::SuperNode) && call.block.after.terminal?)
                method = call.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }
                remaining << [method, owner] if call.is_a?(AST::YieldNode)
                remaining.concat(bindings.map { |_, block| [method, block] }) if call.is_a?(AST::SuperNode)
              end
              # A set, because an array with the same blocks in another order would record the same exit again.
              remaining.to_set
            end

            # The methods that take blocks of the same types share one copy, so an exception that comes from a given
            # block is recorded with its raiser, the part of the block that raised it. Only the calls that give the
            # block take it. A raiser is a part of the block that the running method was given or, in the methods of
            # Proc, of self. The exceptions of any other Proc have none, because it may run while its method runs again
            # with another block.
            def propagate_raises(call, owner, part: owner)
              rows = @raised.fetch(part, {}).flat_map do |exception, raisers|
                passed_raisers(call, owner, part, exception, raisers).flat_map do |raiser, passed|
                  table = raised_table(call, owner, part, [*exception, raiser])
                  passed.map { [*exception, it, table] }
                end
              end
              raise_classes(rows, source: call)
            end

            # Returns the raisers whose exceptions leave the call, each with the raisers that the code around the call
            # knows them by.
            def passed_raisers(call, owner, part, exception, raisers)
              return raisers.transform_values { [part] } if owner.block_literal?

              passed = raisers.slice(nil).transform_values { [nil] }
              given_procs(call, owner).each do |literals, value|
                literals.flat_map { parts_of(it) }.each do |raiser|
                  next unless raisers.key?(raiser)

                  passed[raiser] = passed.fetch(raiser, []) | outer_raisers(value, raiser, exception)
                end
              end
              passed
            end

            # Returns the literals that the call gives as self and as the block, each with the node of the value. The
            # node is nil where the call passes on what the running method was given.
            def given_procs(call, owner)
              self_type = owner.body_scope.self_variable.type
              blocks = @transfers.fetch(:blocks).fetch(call, [])
              given = proc_type?(self_type) ? [[proc_members(self_type), receiver_value(call)]] : []
              given << [blocks, block_value(call.block.first)] if blocks.any?
              given
            end

            def receiver_value(call)
              case call
              in AST::CallNode then call.receiver.last
              in AST::EmbeddedStatementsNode then call.body.last
              in AST::SuperNode then nil
              end
            end

            def block_value(block) = block.is_a?(AST::BlockArgumentNode) ? block.expression.last : block

            def outer_raisers(value, raiser, exception)
              return [raiser] if value.nil? || given_variable?(value)

              value.block_literal? ? @raised.fetch(raiser).fetch(exception).keys : [nil]
            end

            def given_variable?(node)
              return false unless node in AST::LocalVariableReadNode[variable:]
              return true if variable.name == :self

              parameter = node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }&.block_parameter&.first
              variable.equal?(parameter&.variable) && !@assigned.key?(variable)
            end

            def raised_table(call, owner, part, row)
              types = @transfers.fetch(:outer_types).fetch(part, {}).fetch(row, {})
              mark_pending(table_after(call, owner, types), owner.return_variable.type)
            end

            def raise_row(exception)
              [exception.exception_class, exception.exception_origin, @raisers[exception]]
            end

            def raised_tables(exceptions)
              exceptions.group_by { raise_row(it) }.transform_values { |same| merge_tables(same.map(&:table)) }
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

            # The first variable is self, whose type tells which object the instance variables in the table belong to.
            def with_current_types(variables)
              saved = [@current_types, @self_variable]
              @current_types = {}.compare_by_identity
              @self_variable = variables.first
              variables.each { @current_types[it] = it.type }
              result = yield
              @current_types, @self_variable = saved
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
                exits = @completions.last || []
                count = exits.size
                type = block_given? && statement.after.terminal? ? yield(statement) : infer_node(statement)
                if waiting_after?(exits, count)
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

            # Returns whether every path from the code that added the exits past the count waits for a call without a
            # type. What follows such code may never run.
            def waiting_after?(exits, count)
              return false if exits.drop(count).none? { it.kind == :pending }
              return true if !@settled || @current_types.key?(PENDING_CALL)

              # Some path goes on without waiting for the call.
              exits.reject! { it.kind == :pending }
              false
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every kind of node it infers
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every kind of node it infers
            def infer_node(node)
              case node
              in AST::IntegerNode[value:] then integer_type(value)
              in AST::FloatNode then :Float
              in AST::StringNode then :String
              in AST::SymbolNode then :Symbol
              in AST::InterpolatedStringNode
                node.parts.each { infer_node(it) }
                :String
              in AST::EmbeddedStatementsNode then infer_embedded_statements(node)
              in AST::ArrayNode then node.type = infer_array(node)
              in AST::RangeNode then node.type = infer_range(node)
              in AST::TrueNode | AST::FalseNode then :Bool
              in AST::NilNode then :nil
              in AST::LocalVariableReadNode then infer_read(node)
              in AST::ConstantReadNode then infer_constant_read(node)
              in AST::InstanceVariableReadNode | AST::GlobalVariableReadNode
                infer_storage_read(node)
              in AST::ClassVariableReadNode then infer_class_variable_read(node)
              in AST::WriteNode then infer_write(node)
              in AST::OrWriteNode | AST::AndWriteNode
                node.type = infer_logical_write(node)
              in AST::CallNode then node.type = infer_call(node)
              in AST::SuperNode then node.type = infer_super(node)
              in AST::NewInstanceNode then infer_new_instance(node)
              in AST::ProcCallNode then node.type = infer_proc_call(node)
              in AST::RaiseExceptionNode then infer_raise_exception(node)
              in AST::PrimitiveCallNode then infer_primitive_call(node)
              in AST::YieldNode then node.type = infer_yield(node)
              in AST::LambdaNode then infer_lambda(node)
              in AST::IfNode then node.type = infer_if(node)
              in AST::AndNode | AST::OrNode then infer_short_circuit(node).first
              in AST::CaseNode then node.type = infer_case(node)
              in AST::CaseSubjectNode
                @subject_types[node.each_ancestor.find { it.is_a?(AST::CaseNode) }]
              in AST::StatementsNode then node.type = infer_statements(node.body)
              in AST::BeginNode then node.type = infer_begin(node)
              in AST::RetryNode then infer_retry(node)
              in AST::WhileNode | AST::UntilNode
                node.type = infer_loop(node)
              in AST::BreakNode | AST::NextNode | AST::ReturnNode
                infer_jump(node)
              in AST::ClassNode | AST::ModuleNode | AST::SingletonClassNode
                scope = node.body.after
                node.type = with_current_types([scope.variables.after]) { infer_statements(scope.body) }
                forget_storage
                node.type
              in AST::ProgramNode then infer_program(node).tap { forget_storage }
              else nil
              end
            end

            def infer_read(read)
              type = @current_types.fetch(read.variable, :nil)
              note_self_value(read)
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

              !variable.inside?(block)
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
                  base = AST::TypeName.class_of_singleton(non_nil_type(receiver_type))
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
                @constant_types[[owner, name]] || (AST::TypeName.singleton_of(class_constant) if class_constant)
              end
              types.reduce { |type_name, other| least_upper_bound(type_name, other) }
            end

            def constant_write_owner(target, receiver_type)
              return lexical_classes(target).first || :Object unless target.qualified
              return :Object if target.receiver.after.terminal?
              return unless receiver_type && AST::TypeName.singleton?(receiver_type)

              AST::TypeName.class_of_singleton(receiver_type)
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

              if read.is_a?(AST::InstanceVariableReadNode)
                note_member(key)
                read_unassigned(read.name) unless assigned?(read.name)
              end
              widen_storage(key, :nil) unless constructed?(key)
              read.type = point_type(read.name) || @storage_types[key]
            end

            # Every instance of the class of such a variable ran initialize before other code read it, so the nil that
            # no assignment wrote is gone where initialize has assigned the variable. The top level is an Object that
            # ran no initialize, a literal makes its object without one and a class itself runs none.
            def constructed?(key)
              return false unless key.is_a?(Array)

              @constructed.fetch(key) do
                type, name = key
                @constructed[key] = @definitions.key?(type) && !AST::TypeName.singleton?(type) &&
                                    !UNCONSTRUCTED_CLASSES.include?(type) && !native_member?(type, name)
              end
            end

            # The compiler does not read C++. A C++ function may make an instance of a class it returns or raises
            # without initialize. A C++ function that takes an instance reads and writes the data members of the struct
            # of the class it names, which are the instance variables that the methods of that class and of its
            # ancestors use.
            def native_member?(type, name)
              made, taken = native_classes
              return true if ancestors(type).intersect?(made)

              places = member_places.fetch(name, [])
              (ancestors(type) & taken).any? { ancestors(it).intersect?(places) }
            end

            def native_classes
              @native_classes ||= begin
                rows = native_rows(@root)
                made = rows.flat_map { [it.return_variable.type, *@raised.fetch(it, {}).keys.map(&:first)] }
                taken = class_names(rows.flat_map { it.body_scope.variables.map(&:type) })
                # The header for C++ defines the struct of a class that is around such a class too.
                [class_names(made), taken | taken.flat_map { AST::TypeName.enclosing(it) }]
              end
            end

            def class_names(types) = types.compact.map { AST::TypeName.non_nil(it) }.uniq

            # The classes whose bodies read or assign each instance variable. The top level counts as Object.
            def member_places
              @member_places ||= begin
                places = Hash.new { |classes, name| classes[name] = [] }
                @root.each_descendant do |node|
                  next unless node in AST::InstanceVariableReadNode | AST::InstanceVariableTargetNode

                  place = lexical_classes(node).first || :Object
                  places[node.name] << place unless places[node.name].include?(place)
                end
                places
              end
            end

            # The type of the value that every path to this point left in the variable.
            def point_type(name)
              type = @current_types[name]
              type unless type == :assigned
            end

            # Every path to this point has assigned a value that is not nil to the variable. :assigned stands for such a
            # value whose type the table no longer knows.
            def assigned?(name, table = @current_types) = holds_value?(table[name])

            def holds_value?(point) = point == :assigned || (!point.nil? && !nil_in?(point))

            def nil_in?(type) = %i[nil never].include?(type) || AST::TypeName.nilable?(type)

            # The method, the block or the program around an assignment may assign the variable, and so may the code
            # that runs the method or the block.
            def note_write(key)
              writer = @writers.last
              return unless writer

              written = @writes[writer] ||= {}
              @changed = true unless written.key?(key)
              written[key] = true
              nil
            end

            # The callees may have assigned the variables that their bodies and their own callees assign, so the types
            # those variables held are gone, and the code around the call may assign them too.
            def apply_writes(callees)
              callees.compact.flat_map { writes_of(it) }.uniq.each do |key|
                note_write(key)
                forget(key)
              end
              nil
            end

            # A C++ function that takes or returns an instance may write the data members that C++ can reach, from
            # that instance or through its data members, and the compiler does not read C++. :native stands for those
            # members.
            def writes_of(callee)
              native = callee.is_a?(AST::MethodDefinitionNode) && callee.kind == :native_def
              return @writes.fetch(callee, {}).keys unless native

              types = callee.body_scope.variables.filter_map { AST::TypeName.non_nil(it.type) if it.type }
              types.any? { @definitions.key?(it) && !VALUE_CLASSES.include?(it) } ? [:native] : []
            end

            def forget_native_members
              type = @self_variable&.type
              @member_names.fetch(type, []).each { forget([type, it]) if native_member?(type, it) }
              nil
            end

            # An instance variable of another class has another key. Another object of the class of self has the key of
            # self, and the callee may have assigned to self through it.
            def forget(key)
              return forget_native_members if key == :native
              return @current_types.delete(key) unless key.is_a?(Array)

              type, name = key
              return unless type == @self_variable&.type && @current_types.key?(name)

              assigned?(name) ? @current_types[name] = :assigned : @current_types.delete(name)
            end

            # Code that the table does not follow may have assigned any variable, so the types they held are gone. An
            # instance variable that held a value keeps the mark that an assignment wrote it.
            def forget_storage
              members = @member_names.fetch(@self_variable&.type, [])
              @current_types.keys.grep(Symbol).each do |name|
                next if name == PENDING_CALL

                if members.include?(name) && assigned?(name) then @current_types[name] = :assigned
                else @current_types.delete(name)
                end
              end
              nil
            end

            def note_member(key)
              names = @member_names[key.first]
              return if names.include?(key.last)

              names << key.last
              @changed = true
              nil
            end

            # The method reads the variable at a point where it has not assigned it on every path. In initialize the
            # read may see the nil that no assignment wrote. In another method it tells what a call from initialize
            # reads. :all stands for self used as a value, after which any code may read any variable of the object.
            def read_unassigned(name)
              method = @methods.last
              return unless method

              reads = @unassigned_reads[method] ||= {}
              @changed = true unless reads.key?(name)
              reads[name] = true
              return unless method.name == :initialize
              return keep_nil_of_unassigned if name == :all

              widen_storage([method.body_scope.self_variable.type, name], :nil)
            end

            # A callee that runs on the same object reads its variables, so the caller reads what the callee reads and
            # the caller has not assigned.
            def read_unassigned_of(callees)
              names = callees.compact.flat_map { @unassigned_reads.fetch(it, {}).keys }.uniq
              names.each { read_unassigned(it) unless assigned?(it) }
              nil
            end

            # self as the receiver of a call does not leave the method, and the callee tells what the call reads.
            def note_self_value(read)
              return unless read.variable.name == :self

              receiver = read.sub_code_block_name == :receiver && read.parent.is_a?(AST::CallNode) &&
                         read.before.terminal? && read.after.terminal?
              read_unassigned(:all) unless receiver
            end

            def on_self?(call)
              call.receiver.empty? || (call.receiver.to_a in [AST::LocalVariableReadNode[variable: { name: :self }]])
            end

            # Other code may read the object from here on, so the variables that initialize has not assigned on every
            # path to this point keep nil in their types.
            def keep_nil_of_unassigned(table = @current_types)
              method = @methods.last
              return unless method&.name == :initialize

              self_type = method.body_scope.self_variable.type
              @member_names[self_type].each { widen_storage([self_type, it], :nil) unless assigned?(it, table) }
              nil
            end

            # A literal writes its ends without an assignment, so their types come from the type of the range.
            def range_member_type(range_type, name)
              return :Bool if name == :@exclude_end

              range_type[/\[(.*), (.*)\]/, name == :@begin ? 1 : 2].to_sym
            end

            def storage_key(node)
              return node.name if node in AST::GlobalVariableReadNode | AST::GlobalVariableTargetNode

              scope = node.parent
              until scope.is_a?(AST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(AST::MethodDefinitionNode)
              end
              [scope.variables.after.type, node.name]
            end

            # The variable holds a value of this type until code that the table does not follow may assign it. An
            # instance variable whose value gets its type in a later round counts as assigned until then.
            def set_point(target, key, type)
              return if key in [/\ARange\[/, _]

              member = target.is_a?(AST::InstanceVariableTargetNode)
              note_member(key) if member
              point = type || (:assigned if member)
              point && point != :never ? @current_types[target.name] = point : @current_types.delete(target.name)
              nil
            end

            def widen_storage(key, type_name)
              type = least_upper_bound(@storage_types.fetch(key, (:nil unless constructed?(key))), type_name)
              return if type.nil? || (@storage_types.key?(key) && type == @storage_types[key])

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
              base = lexical_classes(node).find { !AST::TypeName.singleton?(it) }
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
              return lexical_classes(parent) unless parent.class_definition?

              body_self = parent.body_scope.variables.after.type
              [AST::TypeName.class_of_singleton(body_self), *lexical_classes(parent)]
            end

            def reachable_sides(type, last)
              return [true, true] if type.nil?

              true_side = type != :nil && !last.is_a?(AST::FalseNode)
              false_side = (%i[nil never Bool].include?(type) || AST::TypeName.nilable?(type)) &&
                           !last.is_a?(AST::TrueNode)
              [true_side, false_side]
            end

            def infer_reachable(terminal, reachable, &)
              terminal.reachable = reachable
              block_given? ? yield : infer_statements(terminal)
            end

            # A condition gives its type, whether it can be truthy, whether it can be falsy, the types of the local
            # variables after it was truthy and their types after it was falsy. Its type alone does not tell the
            # others: a.nil? is a Bool also where a is always nil.
            def infer_condition(terminal)
              result = nil
              type = infer_statements(terminal) do |last|
                result = infer_condition_node(last)
                result.first
              end
              # The last statement decides nothing for a condition that does not reach it, and a condition whose type is
              # still unknown keeps both sides until a later round knows the type.
              result ||= [type, *reachable_sides(type, terminal.last), @current_types, @current_types]
              type ? [type, *result.drop(1)] : [nil, true, true, *result.last(2)]
            end

            def infer_condition_node(node)
              case node
              in AST::StatementsNode then infer_condition(node.body).tap { node.type = it.first }
              in AST::AndNode | AST::OrNode then infer_short_circuit(node)
              in AST::CallNode then infer_condition_call(node)
              else
                type = infer_node(node)
                target = node.is_a?(AST::WriteNode) ? node.target.first : node
                variable = condition_variable(target)
                [type, *reachable_sides(type, node), *narrowed_tables(variable, type)]
              end
            end

            # The key of the variable in the table of types: the definition of a local variable and the name of an
            # instance variable and a global variable.
            def condition_variable(node)
              case node
              in AST::LocalVariableReadNode | AST::LocalVariableTargetNode then node.variable
              in AST::InstanceVariableReadNode | AST::InstanceVariableTargetNode | AST::GlobalVariableReadNode |
                 AST::GlobalVariableTargetNode
                node.name
              else nil
              end
            end

            # A variable of a type T? holds a value where it was truthy and nil where it was falsy. A Bool? that was
            # falsy stays a Bool?, since it holds false or nil there.
            def narrowed_tables(variable, type)
              return [@current_types, @current_types] unless variable && type && AST::TypeName.nilable?(type)

              true_table = @current_types.dup
              true_table[variable] = non_nil_type(type)
              false_table = @current_types.dup
              false_table[variable] = :nil unless type == :Bool?
              [true_table, false_table]
            end

            def infer_if(node)
              entry = @current_types.dup
              _, node.statements.reachable, node.subsequent.reachable, true_table, false_table =
                infer_condition(node.predicate)
              branches = [[node.statements, true_table], [node.subsequent, false_table]]
              @current_types = entry
              infer_branches(branches)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows the two sides in the order they are evaluated and joins what each of them can give
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows the two sides in the order they are evaluated and joins what each of them can give
            def infer_short_circuit(node)
              left_type, left_truthy, left_falsy, left_true, left_false = infer_condition(node.left)
              and_node = node.is_a?(AST::AndNode)
              passed_type = and_node ? falsy_type(left_type) : non_nil_type(left_type)
              node.right.reachable = and_node ? left_truthy : left_falsy
              # The right side of an && runs after a truthy left side, and the right side of an || after a falsy one.
              skip_table, enter_table = and_node ? [left_false, left_true] : [left_true, left_false]
              @current_types = enter_table.dup
              right_type, right_truthy, right_falsy, right_true, right_false = infer_condition(node.right)
              ended = right_type != :never
              @current_types = merge_tables([skip_table, *([@current_types] if ended)])
              node.type = least_upper_bound(passed_type, right_type)
              # A side that the type of the expression excludes stays excluded: a && return is never truthy.
              truthy, falsy = reachable_sides(node.type, nil)
              # Both the way that skips the right side and the right side itself lead to the falsy side of an && and
              # to the truthy side of an ||.
              joined = merge_tables([skip_table, *([and_node ? right_false : right_true] if ended)])
              true_table, false_table = and_node ? [right_true, joined] : [joined, right_false]
              variable = reassigned_variable(node)
              # The value of a || (a = v) and of a && (a = v) is the value that a keeps after it. The table that the
              # two ways give is wider where a way cannot run: an unassigned a is not nil after a ||= 1.
              if variable && node.type && ended
                @current_types[variable] = node.type
                true_table, false_table = narrowed_tables(variable, node.type)
              end
              if and_node
                [node.type, truthy && left_truthy && right_truthy,
                 falsy && (left_falsy || (left_truthy && right_falsy)), true_table, false_table]
              else
                [node.type, truthy && (left_truthy || (left_falsy && right_truthy)),
                 falsy && left_falsy && right_falsy, true_table, false_table]
              end
            end

            def reassigned_variable(node)
              return unless node.left.last in AST::LocalVariableReadNode[variable:]
              return unless node.right.last in AST::WriteNode[target:]

              variable if target.first in AST::LocalVariableTargetNode[variable: ^variable]
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method follows the conditions of every when in the order they are evaluated
            def infer_case(node)
              entry = @current_types.dup
              @subject_types[node] = infer_statements(node.predicate)
              branches = []
              node.conditions.each do |when_node|
                tables = []
                when_node.conditions.each do |condition|
                  infer_node(condition)
                  tables << @current_types.dup
                end
                branches << [when_node.statements, merge_tables(tables)]
              end
              branches << [node.else_clause, @current_types]
              @current_types = entry
              infer_branches(branches)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- one method follows the condition, the body and the jumps of a loop in the order they are evaluated
            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- the loop consumes transfers only after their cleanup has run
            def infer_loop(node)
              enter_loop(node)
              (_, true_side, false_side, true_table, false_table), predicate_exits =
                collect_completions { infer_condition(node.predicate) }
              until_node = node.is_a?(AST::UntilNode)
              continue_side, continue_table, exit_table =
                until_node ? [false_side, false_table, true_table] : [true_side, true_table, false_table]
              @current_types = continue_table.dup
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
                in AST::ReturnNode if target
                  @deferred_blocks.any? { node.inside?(it) && it.inside?(target) && !lambda_literal?(it) }
                in AST::BreakNode if target.is_a?(AST::BlockNode)
                  @deferred_blocks.any? { it.equal?(target) } && !lambda_literal?(target) &&
                  !(target.parent in { callee: { kind: :builtin_def, name: :proc } })
                else false
                end
              raise_failures([:LocalJumpError], source: node) if orphaned

              kind = case node
                     in AST::ReturnNode then :return
                     in AST::BreakNode then :break
                     in AST::NextNode then :next
                     end
              completion = Completion.new(kind:, source: node, target:, type: type == :never ? :nil : type,
                                          table: @current_types.dup,
                                          exception_class: nil, exception_origin: nil, handled: nil,
                                          reached: type != :never)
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
                next merge_point(merged, variable, tables) if variable.is_a?(Symbol)
                next merged[variable] = merge_outer_types(variable, tables) if outer_variable?(variable)

                merged[variable] = tables.map { it.fetch(variable, :nil) }.reduce do |type_name, other|
                  least_upper_bound(type_name, other)
                end
              end
              merged
            end

            # A name is the key of an instance variable or a global variable. A variable that some path leaves unknown
            # is unknown where the paths meet. A mark meets a type that is not nil as a mark, and a type that may be nil
            # leaves nothing to tell that the variable was assigned.
            def merge_point(merged, name, tables)
              types = tables.map { it[name] }
              return if types.include?(nil)

              point = if types.include?(:assigned) then (:assigned if types.all? { holds_value?(it) })
                      else types.reduce { |type_name, other| least_upper_bound(type_name, other) }
                      end
              merged[name] = point if point
              nil
            end

            # A path without the variable left it as the code around the call did.
            def merge_outer_types(variable, tables)
              types = tables.filter_map { it[variable] }
              type = types.map { it[:type] }.reduce { |type_name, other| least_upper_bound(type_name, other) }
              { type:, always: types.size == tables.size && types.all? { it[:always] } }.freeze
            end

            # The mark of a pending call tells of the way into the loop, and every later run comes after it.
            def enter_loop(node)
              return unless @loop_tables.key?(node)

              mark = @current_types.slice(PENDING_CALL)
              @current_types = merge_tables([@current_types, @loop_tables[node]]).merge!(mark)
              nil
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
              in AST::LocalVariableTargetNode[variable:]
                type = infer_statements(write.value)
                value_type = type == :never ? :nil : type
                widen(variable, value_type)
                @current_types[variable] = value_type
                @changed = true unless @assigned.key?(variable)
                @assigned[variable] = true
                if outside_deferred_block?(variable) && !@rewritten.key?(variable)
                  @rewritten[variable] = true
                  @changed = true
                end
                type
              in AST::InstanceVariableTargetNode | AST::GlobalVariableTargetNode => target
                type = infer_statements(write.value)
                key = storage_key(target)
                widen_storage(key, type == :never ? :nil : type)
                target.type = @storage_types[key]
                note_write(key)
                set_point(target, key, type)
                type
              in AST::ClassVariableTargetNode => target
                type = infer_statements(write.value)
                base = lexical_classes(target).find { !AST::TypeName.singleton?(it) }
                widen_class_variable(base, target.name, nil) if base
                target.owners = class_variable_owners(target)
                raise_failures([:RuntimeError], source: write) if target.owners.size > 1
                target.owners.each { widen_class_variable(it, target.name, type == :never ? :nil : type) }
                target.type = class_variable_type(target.owners, target.name)
                type
              in AST::ConstantTargetNode => target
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
              or_write = write.is_a?(AST::OrWriteNode)
              case write.target.after
              in AST::ConstantTargetNode => target
                receiver_type = infer_statements(target.receiver) unless target.receiver.after.terminal?
                target.owners = constant_owners(target, receiver_type)
                class_constant = @definitions.dig(target.owners.last, :constants, target.name) if target.owners.any?
                raise_failures([:NameError], source: write) if !or_write && target.owners.any? && !class_constant
                current_type = constant_type(target.owners, target.name)
                reachable = or_write || reachable_sides(current_type, nil).first
                value_type = skippable { infer_reachable(write.value, reachable) }
                owner = constant_write_owner(target, receiver_type)
                if owner
                  widen_constant(owner, target.name, value_type == :never ? :nil : value_type)
                  target.type = constant_type([owner], target.name)
                end
                least_upper_bound(or_write ? non_nil_type(current_type) : falsy_type(current_type), value_type)
              in AST::ClassVariableTargetNode => target
                base = lexical_classes(target).find { !AST::TypeName.singleton?(it) }
                widen_class_variable(base, target.name, nil) if or_write && base
                target.owners = class_variable_owners(target)
                failures = [(:NameError if !or_write && target.owners.any?), (:RuntimeError if target.owners.size > 1)]
                raise_failures(failures.compact, source: write)
                current_type = class_variable_type(target.owners, target.name)
                reachable = or_write || reachable_sides(current_type, nil).first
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

            # The bodies of the methods a call reaches decide whether it can be truthy and falsy. Its name decides
            # nothing, because a program can reopen a class and define a method of any name again.
            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows the receiver, the call and the bodies it reaches in the order a condition evaluates them
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows the receiver, the call and the bodies it reaches in the order a condition evaluates them
            def infer_condition_call(call)
              receiver = call.receiver.first
              plain = receiver && call.arguments.empty? && call.block.empty? && !call.safe_navigation
              unless plain
                type = call.type = infer_call(call)
                return [type, *reachable_sides(type, nil), @current_types, @current_types]
              end

              receiver_type, receiver_truthy, receiver_falsy, receiver_true, receiver_false =
                infer_condition_node(receiver)
              type = call.type = infer_call_on(call, receiver_type)
              truthy, falsy = reachable_sides(type, nil)
              undecided = [type, truthy, falsy, @current_types, @current_types]
              callees = [call.callee, *(call.nil_callee if receiver_type && AST::TypeName.nilable?(receiver_type))]
              accepted = call.failure_class.nil? && call.nil_failure_class.nil? && callees.all? { it&.kind == :def }
              return undecided unless accepted
              if callees.all? { negating_body?(it) }
                return [type, truthy && receiver_falsy, falsy && receiver_truthy, receiver_false, receiver_true]
              end

              values = callees.map { constant_body(it) }
              return undecided if values.any?(&:nil?)

              sides = [truthy && values.include?(true), falsy && values.include?(false)]
              variable = condition_variable(receiver)
              return [type, *sides, @current_types, @current_types] unless values.uniq.size == 2 && variable

              # The method for a value and the method for nil give different results, so the result tells which of
              # the two the variable holds.
              value_table = @current_types.dup
              value_table[variable] = non_nil_type(receiver_type)
              nil_table = @current_types.dup
              nil_table[variable] = :nil
              [type, *sides, *(values.first ? [value_table, nil_table] : [nil_table, value_table])]
            end

            def constant_body(method_definition)
              case method_definition.body.first.body.to_a
              in [AST::TrueNode] then true
              in [AST::FalseNode] then false
              else nil
              end
            end

            # The body is self ? false : true, with the self of the method itself.
            def negating_body?(method_definition)
              scope = method_definition.body.first
              return false unless scope.body.to_a in [AST::IfNode => if_node]

              (if_node.predicate.to_a in [AST::LocalVariableReadNode[variable:]]) &&
                variable.equal?(scope.self_variable) &&
                (if_node.statements.to_a in [AST::FalseNode]) && (if_node.subsequent.to_a in [AST::TrueNode])
            end

            # rubocop:disable-next Metrics/AbcSize -- one method finds the self around a call that has no receiver
            def infer_call(call)
              receiver = call.receiver.after
              return infer_call_on(call, infer_node(receiver)) unless receiver.terminal?

              scope = call.parent
              until scope.is_a?(AST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(AST::MethodDefinitionNode)
              end
              infer_call_on(call, scope.variables.after.type)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method follows a call in the order it evaluates
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method follows a call in the order it evaluates
            def infer_call_on(call, receiver_type)
              safe_navigation = call.safe_navigation
              nilable = receiver_type && AST::TypeName.nilable?(receiver_type)
              value_type = nilable || safe_navigation ? non_nil_type(receiver_type) : receiver_type
              argument_types =
                if safe_navigation then infer_safe_navigation(call.arguments, receiver_type) { infer_arguments(call) }
                else infer_arguments(call)
                end
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = call.block.after
              block_type =
                case block
                in AST::BlockNode then proc_type(block)
                in AST::BlockArgumentNode then infer_statements(block.expression)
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
              if block.is_a?(AST::BlockNode)
                deferred = (callee && keeps_block?(value_type, rows.first)) ||
                           (call.nil_callee && keeps_block?(:nil, nil_rows.first))
                retarget_returns(block, block) if callee in { kind: :builtin_def, name: :lambda }
                infer_block(block, deferred)
              end
              read_unassigned_of([callee, call.nil_callee]) if on_self?(call)
              argument_types.keys.zip(parameters) { |argument, parameter| argument.parameter = parameter } if parameters
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              nil_path_rows = parameters ? place_nil_argument_paths(call, rows, value_type, positional_types) : []
              literal_type = (block_type if block.is_a?(AST::BlockNode))
              accepted = [(callee if parameters), (call.nil_callee if nil_parameters), *nil_path_rows].compact
              @transfers.fetch(:blocks)[call] = proc_type?(block_type) ? proc_members(non_nil_type(block_type)) : []
              accepted.each { propagate_raises(call, it) }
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
              if (callee in { kind: :builtin_def, name: :proc }) && block.is_a?(AST::BlockArgumentNode)
                failures << (:ArgumentError if block_type && AST::TypeName.nilable?(block_type))
              end
              raise_failures(failures.compact.uniq, source: call) if failures.include?(nil)
              merge_ends(call, accepted)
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
              fails = failures.any? && failures.all? && !undetermined
              type = least_upper_bound(type, :nil) if safe_navigation && value_type != receiver_type
              settled_type(type, [receiver_type, *argument_types.values], fails:)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the method around a super, its owner and the next method after the owner and binds the arguments to it
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the method around a super, its owner and the next method after the owner and binds the arguments to it
            def infer_super(super_node)
              method_definition = super_node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }
              argument_types = infer_arguments(super_node)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = super_node.block.after
              block_type =
                case block
                in AST::BlockNode then proc_type(block)
                in AST::BlockArgumentNode then infer_statements(block.expression)
                else nil
                end
              if method_definition
                self_type = method_definition.body_scope.variables.after.type
                original, = @instances.find { |_, instances| instances.values.any? { it.equal?(method_definition) } }
                owner, = @definitions.find { |_, entry| entry[:methods][original.name]&.any? { it.equal?(original) } }
                rows = lookup_method(self_type, original.name, after: owner)
              end
              if method_definition && block.terminal?
                received_type = @block_types[method_definition]
                members = yielded_members(method_definition)
                restart_blocks(method_definition, members, certain: false)
                block_type =
                  if @block_keys.fetch(method_definition, []).empty? then :nil
                  elsif !proc_type?(received_type) then received_type
                  elsif members.any?
                    numbers = members.map { @proc_numbers[it] }.sort.join(",")
                    :"Proc{#{numbers}}#{"?" if received_type.end_with?("?")}"
                  end
              end
              marks = (assignment_marks(@current_types, self_type) if method_definition&.name == :initialize)
              callee, parameters = resolve_call(self_type, rows, arguments, block_type, marks:)
              super_node.callee = callee
              mismatched = callee && !parameters
              @mismatched_callees << [super_node, :callee] if mismatched
              if block.is_a?(AST::BlockNode)
                deferred = callee && keeps_block?(self_type, rows.first)
                retarget_returns(block, block) if callee in { kind: :builtin_def, name: :lambda }
                infer_block(block, deferred)
              end
              # The initialize of the superclass went on from the assignments made here and read what it reads there.
              continued = marks && @initialize_entries.key?(callee)
              continued ? @current_types.merge!(@initialize_exits.fetch(callee, {})) : read_unassigned_of([callee])
              argument_types.keys.zip(parameters) { |argument, parameter| argument.parameter = parameter } if parameters
              positional_types = arguments.filter_map { |argument_name, type| type unless argument_name }
              nil_path_rows = parameters ? place_nil_argument_paths(super_node, rows, self_type, positional_types) : []
              return :never if mismatched

              literal_type = (block_type if block.is_a?(AST::BlockNode))
              accepted = [(callee if parameters), *nil_path_rows].compact
              @transfers.fetch(:blocks)[super_node] =
                proc_type?(block_type) ? proc_members(non_nil_type(block_type)) : []
              accepted.each { propagate_raises(super_node, it) }
              _, transfers = collect_completions { accepted.each { propagate_transfers(super_node, it) } }
              breaks, outgoing = transfers.partition { it.kind == :break && it.target.equal?(block) }
              outgoing.each { route_completion(it) }
              break_type = breaks.map(&:type).reduce { |left, right| least_upper_bound(left, right) }
              raise_failures([:TypeError], source: super_node) unless nil_path_rows.all?
              merge_ends(super_node, accepted)
              return_types = accepted.map { callee_type(it, block_type, literal_type) }
              type = return_types.reduce { |type_name, other| least_upper_bound(type_name, other) }
              type = settled_type(type, argument_types.values)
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
              until scope.is_a?(AST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(AST::MethodDefinitionNode)
              end
              instance_type = AST::TypeName.class_of_singleton(scope.variables.after.type)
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
                [callee, *nil_path_rows].compact.each { propagate_raises(new_instance, it) }
                raise_failures([:TypeError], source: new_instance) unless nil_path_rows.all?
                propagate_transfers(new_instance, callee)
                merge_ends(new_instance, [callee])
              end
              return :never if mismatched
              return instance_type unless callee

              type = settled_type(callee.return_variable.type, argument_types.values)
              [nil, :never].include?(type) ? type : instance_type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the Proc in the self around it, records the arguments in its literals and returns their type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the Proc in the self around it, records the arguments in its literals and returns their type
            def infer_proc_call(proc_call)
              scope = proc_call.parent
              until scope.is_a?(AST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(AST::MethodDefinitionNode)
              end
              proc_type = scope.variables.after.type
              argument_types = infer_arguments(proc_call)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              block = proc_call.block.after
              block_type = block.terminal? ? :nil : infer_statements(block.expression)
              members = proc_type?(proc_type) ? proc_members(non_nil_type(proc_type)) : []
              proc_call.callees = callees(members)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              apply_writes(members)
              propagate_block_exits(proc_call, accepted, arguments)
              raise_failures([:ArgumentError], source: proc_call) if accepted.any? && accepted.size < members.size
              return unless proc_type?(proc_type)

              record_invocation(members, arguments, block_type)
              invoked_type(members, arguments, argument_types)
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength -- one method infers the protected body, the else clause and the rescue clauses and merges the types and the tables of the ways that end
            # rubocop:disable-next Metrics/PerceivedComplexity -- retry returns to the body before ordinary exits run cleanup
            def infer_begin(node)
              enter_loop(node)
              body_type, raised = collect_completions { infer_statements(node.statements) }
              normal_type = raised.any? { it.kind == :pending } ? :never : body_type
              outgoing = []
              if node.else_clause
                else_type, outgoing = collect_completions { infer_reachable(node.else_clause, normal_type != :never) }
                normal_type = else_type unless normal_type == :never
              end
              normal_table = @current_types
              normal = Completion.new(kind: :normal, source: node, target: nil, type: normal_type, table: normal_table,
                                      exception_class: nil, exception_origin: nil, handled: nil)
              outgoing.concat(infer_rescue_clauses(node, raised))
              awaiting_result = normal_type.nil? && outgoing.any? { it.kind == :pending }
              outgoing << normal unless normal_type == :never || awaiting_result
              pending, leaving = outgoing.partition { it.kind == :pending }
              pending.each { route_completion(it) }
              retries, exits = leaving.partition { it.kind == :retry && it.target.equal?(node) }
              retry_tables = retries.map do |retry_exit|
                retry_exit.table.reject { |key, _| defined_inside?(key, node) }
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
                                          handled: nil)
              route_completion(completion)
              note_halt
              :never
            end

            # A C++ catch clause knows the class of an exception but not which call raised it, so the exceptions of one
            # class that leave the same chain cannot have a copy of the ensure clause for each call.
            def ensured_exits(node, exits)
              exits.group_by do |completion|
                source = completion.source
                left = [source, *source.each_ancestor].find { it.equal?(node) || it.parent.equal?(node) }
                owner = left.is_a?(AST::RescueNode) ? left : node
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
              (@ensure_sources[copy] ||= []).concat(completions.map(&:source))
              @current_types = merge_tables(completions.map(&:table))
              forget_storage
              handled = @handled
              # A rescue clause still handles an exception that it raises again, but a jump out of it ends the handling.
              @handled = (completion.handled || handled).dup
              @handled << [completion.exception_class, true] if completion.kind == :exception
              @handled << [owner.exception_class, false] if owner.is_a?(AST::RescueNode)
              type, outgoing = collect_completions { infer_reachable(copy.statements, true) }
              @handled = handled
              origins = @transfers.fetch(:origins)
              settled = type != :never && outgoing.none? { it.kind == :pending }
              inherited = completions.flat_map { origins.fetch(it, []).to_a }
              outgoing.each { origins[it] = (origins.fetch(it, []) + inherited).to_set }
              return outgoing unless settled

              left = completions.map { it.with(table: @current_types) }
              left.zip(completions) do |leaving, arrival|
                origins[leaving] = origins.fetch(arrival, [])
                @raisers[leaving] = @raisers[arrival]
              end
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
              clauses = node.rescue_clauses.reject { copies.key?(it) }
              clauses.each { @rescue_templates[it] ||= it.duplicate }
              caught = clauses.to_h { [it, []] }.compare_by_identity
              tried = {}.compare_by_identity
              handled_anywhere = [created_class(:RuntimeError), *@rescue_copies.each_value.flat_map(&:keys)].uniq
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
                  forget_storage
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
                                             exception_class: nil, exception_origin: nil, handled: nil)
                end
              end
              @current_types = entry
              outgoing
            end

            # An unreachable jump keeps its type contribution without running cleanup. One in code that waits for a call
            # without a type gives none until a later round infers that code.
            def route_completion(completion)
              destination = @completions.last
              if destination.nil? && %i[return break next].include?(completion.kind)
                ensured = inside_ensured_begin?(completion.source, completion.target)
                destination = @completions.rfind { !it.nil? } unless ensured
                completion = unreached(completion)
              end
              destination.push(completion) if destination.is_a?(Array)
              nil
            end

            def inside_ensured_begin?(node, target)
              ancestor = node.each_ancestor.find do |candidate|
                candidate.equal?(target) ||
                  (candidate.is_a?(AST::BeginNode) && !candidate.ensure_clause.after.terminal?)
              end
              !ancestor.equal?(target)
            end

            def unreached(completion)
              origins = @transfers.fetch(:origins)
              completion.with(reached: false).tap { origins[it] = origins.fetch(completion, []) }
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
              class_names = rescue_node.exceptions.map { AST::TypeName.class_of_singleton(non_nil_type(infer_node(it))) }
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
              created = class_names.map { created_class(it) }.uniq
              callees.each { propagate_raises(source, it) }
              raise_classes(created, source:)
            end

            # A missing initialize is not a compile error here, because the values at run time decide whether the
            # operation fails.
            def created_class(class_name)
              return class_name if UNINITIALIZED_EXCEPTIONS.include?(class_name) || !@definitions.key?(class_name)

              lookup_method(class_name, :initialize) ? class_name : :NoMethodError
            end

            def fail_with(class_names, node:)
              @failed_classes.concat(class_names - @failed_classes)
              node_classes = @failing_nodes[node] ||= []
              node_classes.concat(class_names - node_classes)
              nil
            end

            # The initialize of one of these exceptions may fail with another class, which this loop then reaches.
            def infer_failures
              @failed_classes.each do |class_name|
                created = created_class(class_name)
                next unless @definitions.key?(created)

                failure = @failures[class_name] ||= AST::RaiseExceptionNode.new(span: nil, forwarding: false)
                failure.exception_class = created
                UNINITIALIZED_EXCEPTIONS.include?(created) ? prepare_message(failure) : bind_initialize(failure)
              end
              nil
            end

            def bind_initialize(failure)
              rows = lookup_method(failure.exception_class, :initialize)
              failure.callee, parameters = resolve_call(failure.exception_class, rows, [], nil)
              mismatched = failure.callee && !parameters
              failure.failure_class = (:ArgumentError if mismatched)
              @mismatched_callees << [failure, :callee] if mismatched
              nil
            end

            # Ruby gives the exception a message without a call of initialize. The initialize of Exception prepares the
            # message here, so it runs alone, on an object that no initialize of a subclass has assigned to. The
            # variables that it leaves unassigned keep nil.
            def prepare_message(failure)
              type = failure.exception_class
              callee, parameters = resolve_call(type, lookup_method(:Exception, :initialize), [], nil)
              failure.callee = (callee if parameters)
              continue_initialize(callee, {}) if @initialize_entries.key?(callee)
              assigned = parameters ? @initialize_exits.fetch(callee, {}) : {}
              @member_names[type].each { widen_storage([type, it], :nil) unless assigned.key?(it) }
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- an exception cannot be routed until panic and re-raise are distinguished
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- keep the current exception and the active handling period separate
            def raise_classes(classes, source:)
              return unless @completions.last

              classes.each do |exception_class, origin, raiser, table|
                origin ||= :new
                if origin == :current && exception_class == :current
                  current = @handled.rassoc(true)&.first
                  exception_class = current || :current
                  origin = :new if current.nil? && @handled.any?
                  raiser = nil if current
                end
                if @handled.any?
                  next note_halt if origin == :new
                  next note_halt if origin == :unknown && @handled.none? do |handled_class, _|
                    [exception_class, :current].include?(handled_class)
                  end
                end

                completion = Completion.new(kind: :exception, source:, target: nil, type: nil,
                                            table: table || @current_types.dup, exception_class:,
                                            exception_origin: origin, handled: @handled.dup)
                @raisers[completion] = raiser
                route_completion(completion)
              end
              nil
            end

            def widen_raised(owner, rows)
              raised = @raised[owner] ||= {}
              rows.each do |*exception, raiser|
                raisers = raised[exception] ||= {}.compare_by_identity
                next if raisers.key?(raiser)

                raisers[raiser] = true
                @changed = true
              end
              nil
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method picks the class a raise creates or raises by the types of its arguments and binds the message to initialize
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method picks the class a raise creates or raises by the types of its arguments and binds the message to initialize
            def infer_raise_exception(node)
              argument_types = infer_arguments(node)
              types = argument_types.values
              nilable = types.first && AST::TypeName.nilable?(types.first)
              types = [non_nil_type(types.first), *types.drop(1)] if nilable
              first_type = types.first
              class_name = AST::TypeName.class_of_singleton(first_type)
              message_types = types == [:String] ? types : types.drop(1)
              node.exception_class =
                if types == [:String] then :RuntimeError
                elsif first_type && AST::TypeName.singleton?(first_type) &&
                      ancestors(class_name).include?(:Exception) &&
                      [[], [:String], [:String?], [:nil]].include?(message_types)
                  class_name
                end
              if node.exception_class
                message_arguments = message_types.map { [nil, it] }
                rows = lookup_method(node.exception_class, :initialize)
                node.callee, parameters = resolve_call(node.exception_class, rows, message_arguments, nil)
                failure = failure_class(rows, node.callee, parameters)
                @mismatched_callees << [node, :callee] if failure == :ArgumentError
                argument_types.keys.last.parameter = parameters.first if parameters && message_arguments.any?
                if parameters
                  nil_path_rows = place_nil_argument_paths(node, rows, node.exception_class, message_types)
                  callees = [node.callee, *nil_path_rows].compact
                  callees.each { propagate_raises(node, it) }
                  merge_ends(node, callees)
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
              until scope.is_a?(AST::ScopeNode) && (scope.variables.after in { name: :self })
                scope = scope.parent
                scope = scope.body.after if scope.is_a?(AST::MethodDefinitionNode)
              end
              array_type = scope.variables.after.type
              argument_types = infer_arguments(primitive_call)
              index_type = argument_types.values.first
              nilable = index_type && AST::TypeName.nilable?(index_type)
              raise_failures([:TypeError], source: primitive_call) if nilable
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

              nilable = positional_types.each_index.select do |index|
                positional_types[index] && AST::TypeName.nilable?(positional_types[index])
              end
              selected = []
              (1..nilable.size).flat_map { nilable.combination(it).to_a }.each do |nil_arguments|
                types = positional_types.dup
                nil_arguments.each { types[it] = :nil }
                row = select_row(rows, self_type, types)
                node.nil_argument_paths.insert_before(
                  AST::NilArgumentPathNode.new(span: node.span, nil_arguments:, callee: row)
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
              nilable = type && AST::TypeName.nilable?(type)
              value_type = nilable ? non_nil_type(type) : type
              string = value_type && [value_type, *ancestors(class_of(value_type))].include?(:String)
              rows = lookup_method(value_type, :to_s) if value_type && !string
              embedded.callee, parameters = resolve_call(value_type, rows, [], nil)
              nil_rows = lookup_method(:nil, :to_s) if nilable
              embedded.nil_callee, nil_parameters = resolve_call(:nil, nil_rows, [], nil)
              @mismatched_callees << [embedded, :callee] if embedded.callee && !parameters
              @mismatched_callees << [embedded, :nil_callee] if embedded.nil_callee && !nil_parameters
              accepted = [(embedded.callee if parameters), (embedded.nil_callee if nil_parameters)].compact
              accepted.each do |callee|
                propagate_raises(embedded, callee)
                propagate_transfers(embedded, callee)
              end
              failures = []
              if value_type && value_type != :never
                embedded.failure_class = (failure_class(rows, embedded.callee, parameters) unless string)
                failures << embedded.failure_class
              end
              if nilable
                embedded.nil_failure_class = failure_class(nil_rows, embedded.nil_callee, nil_parameters)
                failures << embedded.nil_failure_class
              end
              raise_failures(failures.compact.uniq, source: embedded) if failures.include?(nil)
              merge_ends(embedded, accepted)
              type
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method finds the method a yield is in, records the arguments in the literals that method was given and returns their type
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method finds the method a yield is in, records the arguments in the literals that method was given and returns their type
            def infer_yield(yield_node)
              argument_types = infer_arguments(yield_node)
              arguments = argument_types.map { |argument, type| [argument.name, type == :never ? :nil : type] }
              method_definition = yield_node.each_ancestor.find { it.is_a?(AST::MethodDefinitionNode) }
              members = yielded_members(method_definition)
              yield_node.callees = callees(members)
              accepted = members.select { accepts_arguments?(it, arguments.map(&:first)) }
              apply_writes(members)
              restart_blocks(method_definition, accepted)
              propagate_block_exits(yield_node, accepted, arguments)
              block_type = @block_types[method_definition]
              failures = [(:ArgumentError if accepted.size < members.size)]
              failures << :LocalJumpError if block_type && AST::TypeName.nilable?(block_type)
              raise_failures(failures.compact, source: yield_node) if accepted.any?
              return :never if @block_keys.fetch(method_definition, []).empty?
              return unless proc_type?(block_type)

              # A yield has no way to pass a block.
              record_invocation(members, arguments, :nil)
              invoked_type(members, arguments, argument_types)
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
              procs = procs.select { proc_return_signature(it) == return_signature }
              procs.flat_map { proc_members(it) }.uniq
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength -- block exit tables need the same parameter bindings as the body
            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity -- separate exits that are consumed by the block from transfers that leave it
            def infer_block(block, deferred)
              parameters = [*block.positional_parameters, *block.keyword_parameters, *block.block_parameter]
              entry = @current_types
              @current_types = start_table(block, entry)
              kept = enter_block(block, entry, deferred)
              parameters.each { @current_types[it.variable] = it.variable.type }
              @deferred_blocks << block if deferred
              handled = @handled
              @handled = []
              body_type, exits = collect_completions do
                invocations = @invocations.fetch(block, []).select { accepts_arguments?(block, it.first.map(&:first)) }
                bind_block_parameters(block, invocations)
                infer_block_body(block, invocations)
              end
              @handled = handled
              exceptions, transfers = exits.partition { it.kind == :exception }
              local, outgoing = transfers.partition { ends_block?(it, block) }
              outgoing.concat(local.select(&:earlier_run))
              @deferred_blocks.pop if deferred
              breaks, following = local.partition { it.kind == :break && !lambda_literal?(block) }
              transfers = (outgoing + breaks).reject { it.kind == :pending }.map do |completion|
                filtered = completion.with(table: completion.table.reject { |variable, type| entry[variable] == type })
                @transfers.fetch(:origins)[filtered] = @transfers.fetch(:origins).fetch(completion, [])
                filtered
              end
              record_block_exits(block, exceptions, transfers, entry)
              jump_types(body_type, following).each { widen(block.return_variable, it) }
              widen(block.return_variable, body_type)
              end_tables = following.map { without_block_variables(it.table, block) }
              end_tables << without_block_variables(@current_types, block) unless body_type == :never
              note_stop(block, end_tables, exceptions + outgoing + breaks) if @invocations.key?(block)
              join_loop_table(block, end_tables)
              break_tables = breaks.map { without_block_variables(it.table, block) }
              @current_types = merge_tables([entry, @loop_tables[block], *break_tables].compact)
              @current_types.merge!(kept)
              @writers.pop
              nil
            end

            # When a default value stops every call before the body, no call takes the type of the body.
            def infer_block_body(block, invocations)
              stops = stopping_parameters(block, invocations)
              return infer_statements(block.body_scope.body) if stops.empty? || stops.include?(nil)

              ended = stops.all? { @default_ends[it] == :never }
              @completions << (ended ? nil : false)
              infer_statements(block.body_scope.body)
              @completions.pop
              :never if ended
            end

            # Only the calls tell which default values come before the body, so a body without a call waits for one.
            def stopping_parameters(block, invocations)
              return [parts_of(block).find { !it.equal?(block) && may_stop?(it) }] unless @invocations.key?(block)

              invocations.map { |arguments, _| stopping_parameter(block, arguments) }
            end

            def ends_block?(completion, block)
              completion.target.equal?(block) || completion.target.equal?(block.body.after)
            end

            # A block that runs later may run before the assignments that follow it and after any of them, so its body
            # starts without the types and the marks of the storage. Making the block runs none of it, so the caller
            # puts them back after it. A block that runs during the call starts from the table after the writes of the
            # callee, which include the writes of the block. The block owns the writes of its body, which the methods
            # that run it take.
            def enter_block(block, entry, deferred)
              @writers << block
              kept = entry.select { |key, _| key == PENDING_CALL || (deferred && key.is_a?(Symbol)) }
              kept.each_key { @current_types.delete(it) }
              kept
            end

            # All calls of a block share one function, but only the calls that leave out a parameter run its default
            # value, so the exits of the default value are recorded in the parameter.
            def record_block_exits(block, exceptions, transfers, entry)
              parts_of(block).each do |part|
                raised, exceptions = exceptions.partition { it.source.inside?(part) }
                left, transfers = transfers.partition { it.source.inside?(part) }
                widen_raised(part, raised.map { raise_row(it) })
                record_outer_types(part, raised_tables(raised).transform_values { changed_types(it, block, entry) })
                record_transfers(block, left, part:)
              end
              nil
            end

            def changed_types(table, block, entry)
              visible_types(table.reject { |key, type| entry[key] == type }, block)
            end

            def propagate_block_exits(call, blocks, arguments)
              blocks.each do |block|
                run_parts(block, arguments)
                  .each { propagate_raises(call, block, part: it) }
                  .each { propagate_transfers(call, block, part: it) }
              end
              nil
            end

            # Returns the parameters whose default values the call runs and the block, up to the one that stops it.
            def run_parts(block, arguments)
              parts = [*omitted_parameters(block, arguments), block]
              stop = stopping_parameter(block, arguments) || block
              parts.take(parts.index { it.equal?(stop) } + 1)
            end

            # Returns the first parameter whose default value the call takes and which is not known to complete. The
            # number of elements of an array decides at run time whether a call takes the one of a positional parameter.
            def stopping_parameter(block, arguments)
              parameters = omitted_parameters(block, arguments)
              parameters -= block.positional_parameters.to_a if splats?(block, arguments)
              parameters.find { may_stop?(it) && @default_ends[it] != :completes }
            end

            # A literal always completes, so no call waits for the inference of one.
            def may_stop?(parameter)
              value = parameter.value.after
              !value.terminal? && !(IMMEDIATE_LITERALS.include?(value.class) && value.after.terminal?)
            end

            # A default value that never completed can complete in a later round, but not the other way around.
            def note_default_end(parameter, ending)
              return if ending == :waits || [ending, :completes].include?(@default_ends[parameter])

              @default_ends[parameter] = ending
              @changed = true
              nil
            end

            # A jump in a default value can end the call of the block with a value.
            def note_default_exits(block, parameter, exits)
              return if @returning_defaults.key?(parameter) || exits.none? { ends_block?(it, block) }

              @returning_defaults[parameter] = true
              @changed = true
              nil
            end

            def retarget_returns(block, node)
              node.sub_code_blocks.each_value do |terminal_node|
                terminal_node.each do |child|
                  child.target = block if child.is_a?(AST::ReturnNode) && !child.target&.inside?(block)
                  unless child in AST::MethodDefinitionNode | AST::LambdaNode
                    retarget_returns(block, child)
                  end
                end
              end
              nil
            end

            def infer_lambda(lambda_node)
              type = proc_type(lambda_node)
              infer_block(lambda_node, true)
              type
            end

            def without_block_variables(table, block)
              table.reject { |key, _| key.is_a?(AST::VariableDefinitionNode) && key.parent.equal?(block.body.after) }
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method binds every yield to the parameters by the rule of the literal and then infers the default values the yields leave out
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method binds every yield to the parameters by the rule of the literal and then infers the default values the yields leave out
            def bind_block_parameters(block, invocations)
              positional_parameters = block.positional_parameters.to_a
              parameters = [*positional_parameters, *block.keyword_parameters]
              block_parameter = block.block_parameter.after
              passed = []
              defaulted = invocations.flat_map do |arguments, block_type|
                names = arguments.map(&:first)
                passed << [block_parameter.variable, block_type] unless block_parameter.terminal?
                if splats?(block, arguments)
                  array_type = arguments.first.last
                  passed.concat(positional_parameters.map { [it.variable, array_element_type(array_type)] })
                  passed << [positional_parameters.first.variable, :nil] if array_type.end_with?("?")
                else
                  passed.concat(bind_arguments(block, names).zip(arguments.map(&:last)).select(&:first))
                end
                missing = omitted_parameters(block, arguments)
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
                ending = infer_block_default_value(block, candidate)
                next unless passed_types.key?(variable)

                @current_types = merge_tables([(@current_types if ending == :completes), passed_table].compact)
              end
              nil
            end

            def infer_block_default_value(block, parameter)
              exits = @completions.last
              count = exits.size
              ending = infer_default_value(parameter)
              note_default_end(parameter, ending)
              note_default_exits(block, parameter, exits.drop(count))
              ending
            end

            # An array has its length only at run time, so a call that splats one may leave out every parameter.
            def omitted_parameters(block, arguments)
              parameters = [*block.positional_parameters, *block.keyword_parameters]
              return parameters if splats?(block, arguments)

              variables = bind_arguments(block, arguments.map(&:first))
              parameters.reject { |candidate| variables.any? { it.equal?(candidate.variable) } }
            end

            def splats?(block, arguments)
              return false if lambda_literal?(block) || arguments.size != 1 || arguments.first.first

              count = block.positional_parameters.count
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
            def resolve_call(self_type, rows, arguments, block_type, marks: nil)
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
              if %i[def attr_reader attr_writer].include?(callee.kind)
                infer_method(callee, self_type, bound_types, marks:)
              end
              apply_writes([callee])
              [callee, parameters]
            end

            def block_key(self_type, method_definition, block_type)
              return [] if block_type == :nil
              return [nil, nil] unless proc_type?(block_type)

              base = non_nil_type(block_type)
              strict = proc_members(base).any? { lambda_literal?(it) || !it.keyword_parameters.after.terminal? }
              return [proc_origins(block_type)] if strict || keeps_block?(self_type, method_definition)

              [proc_parts(base).map { |types, _keyword_types, _return_type| types.size }, proc_return_signature(base)]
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
              return true if node.is_a?(AST::SuperNode) && node.block.after.terminal?

              node.sub_code_blocks.each_value.any? do |terminal_node|
                child = terminal_node.after
                until child.terminal? ||
                      (!child.is_a?(AST::MethodDefinitionNode) && inherits_block?(child))
                  child = child.after
                end
                !child.terminal?
              end
            end

            def reads_variable?(node, variable)
              return true if node in AST::LocalVariableReadNode[variable: ^variable]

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
                value_type = AST::TypeName.nilable?(type_name) ? non_nil_type(type_name) : type_name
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
              declared_count = method_definition.positional_parameters.count
              names = Array.new([key[1].size - declared_count, 0].max) + key[2].map(&:first)
              variables = names.map { AST::VariableDefinitionNode.new(span: nil, name: it) }
              names.zip(variables) do |name, variable|
                method_definition.body_scope.variables.insert_before(variable)
                chain = name ? method_definition.keyword_parameters : method_definition.positional_parameters
                chain.insert_before(AST::ParameterNode.new(span: nil, variable:))
              end
              forwarding_calls(method_definition.body.after).each do |call|
                names.zip(variables) do |name, variable|
                  argument = AST::ArgumentNode.new(span: call.span, name:)
                  read = AST::LocalVariableReadNode.new(span: call.span, variable:)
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
                  calls << child if child in AST::CallNode[forwarding: true] |
                                             AST::SuperNode[forwarding: true] |
                                             AST::NewInstanceNode[forwarding: true] |
                                             AST::ProcCallNode[forwarding: true] |
                                             AST::RaiseExceptionNode[forwarding: true]
                  calls.concat(forwarding_calls(child)) unless child.is_a?(AST::MethodDefinitionNode)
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
            def infer_method(method_definition, self_type, bound_types, marks: nil)
              scope = method_definition.body.after
              widen(scope.variables.after, self_type)
              bound_types.each { |parameter, type| widen(parameter, type) }
              continue_initialize(method_definition, marks) if marks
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
                  if keyword && IMMEDIATE_LITERALS.include?(value.class) && value.after.terminal?
                    literal_keywords << parameter
                  end
                  parameters << parameter
                  parameter = parameter.after
                end
              end
              handled = @handled
              @handled = []
              end_table = nil
              @methods << method_definition
              @writers << method_definition
              body_type, raised = collect_completions do
                # Not in the order of the parameters, since a super in a default value passes the keywords whose
                # default values are literals with their values, as in Ruby.
                omitted = (literal_keywords | parameters).reject do |candidate|
                  candidate.value.after.terminal? || bound_types.any? { it.first.equal?(candidate.variable) }
                end
                with_current_types([scope.variables.after, *(parameters - omitted).map(&:variable)]) do
                  @current_types.merge!(@initialize_entries.fetch(method_definition, {}))
                  type = infer_default_values_and_body(omitted, scope.body)
                  end_table = @current_types unless type == :never
                  type
                end
              end
              @handled = handled
              returns, exceptions = raised.partition { it.kind == :return && it.target.equal?(method_definition) }
              widen(method_definition.return_variable, body_type)
              jump_types(body_type, returns).each { widen(method_definition.return_variable, it) }
              ends = [end_table, *returns.map(&:table)].compact
              finish_initialize(method_definition, ends) if ends.any? && method_definition.name == :initialize
              @methods.pop
              @writers.pop
              raised = exceptions.select { it.kind == :exception }
              widen_raised(method_definition, raised.map { raise_row(it) })
              note_stop(method_definition, ends, exceptions)
              ending = returns.select { it.reached && !ends_only_earlier_run?(it, method_definition) }
              record_method_ends(method_definition, [end_table, *ending.map(&:table)].compact, raised)
              leaving = returns.select(&:earlier_run) + exceptions.reject { %i[exception pending].include?(it.kind) }
              record_transfers(method_definition, leaving)
              nil
            end

            # The method was given the block before this run started.
            def ends_only_earlier_run?(completion, method_definition)
              origins = @transfers.fetch(:origins).fetch(completion, [])
              completion.earlier_run && origins.any? { |method, _| method.equal?(method_definition) }
            end

            def record_method_ends(method_definition, ends, raised)
              tables = raised_tables(raised)
              tables[:end] = merge_tables(ends) if ends.any?
              outer = tables.transform_values { |table| table.select { |key, _| outer_variable?(key) } }
              record_outer_types(method_definition, outer)
            end

            # Ruby evaluates the default values before the body, so a default value that never completes or waits for a
            # call without a type stops what follows it, like a statement does.
            def infer_default_values_and_body(omitted, body)
              depth = @completions.size
              omitted.each do |parameter|
                ending = infer_default_value(parameter)
                @completions << (ending == :never ? nil : false) unless ending == :completes
              end
              body_type = infer_statements(body)
              dead_code_markers = @completions.pop(@completions.size - depth)
              return body_type if dead_code_markers.empty?

              :never if dead_code_markers.first.nil?
            end

            # Returns how the default value ends: :never, :waits for a call without a type, or :completes.
            def infer_default_value(parameter)
              exits = @completions.last || []
              count = exits.size
              type = infer_statements(parameter.value)
              value_type = type == :never ? :nil : type
              @current_types[parameter.variable] = value_type
              widen(parameter.variable, value_type)
              return :waits if waiting_after?(exits, count)

              type == :never ? :never : :completes
            end

            # The initialize of a superclass that super calls goes on from the assignments of the initialize that calls
            # it. Every super that reaches it has made the assignments it starts from.
            def continue_initialize(method_definition, marks)
              known = @initialize_entries[method_definition]
              common = known ? known.slice(*marks.keys) : marks
              return if known == common

              @initialize_entries[method_definition] = common
              @changed = true if @inferred.key?(method_definition)
              nil
            end

            # new returns the object where initialize ends, so the variables that some end leaves unassigned keep nil.
            # The initialize that super calls returns to its caller, which goes on from the assignments made up to
            # that end.
            def finish_initialize(method_definition, ends)
              marks = assignment_marks(merge_tables(ends), method_definition.body_scope.self_variable.type)
              @initialize_exits[method_definition] = marks
              keep_nil_of_unassigned(marks) unless @initialize_entries.key?(method_definition)
              nil
            end

            # The instance variables that every path has assigned, without the types they hold.
            def assignment_marks(table, self_type)
              @member_names[self_type].select { assigned?(it, table) }.to_h { [it, :assigned] }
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

                self_declared = row.body_scope.variables.after.type
                pairs = (self_declared ? [[self_type, self_declared]] : []) + argument_types.zip(declared)
                row_grades = []
                pairs.each do |actual_type, expected|
                  nilable = actual_type && AST::TypeName.nilable?(actual_type)
                  actual = nilable ? non_nil_type(actual_type) : actual_type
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
              else AST::TypeName.non_nil(type_name)
              end
            end

            def falsy_type(type_name)
              case type_name
              in nil | :nil | :Bool | :Bool? then type_name
              else AST::TypeName.nilable?(type_name) ? :nil : :never
              end
            end

            # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one method merges nil, T? and the integer widths
            # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one method merges nil, T? and the integer widths
            def least_upper_bound(type_name, other)
              return other if type_name.nil? || type_name == :never
              return type_name if other.nil? || other == :never || type_name == other

              left, right = [type_name, other].map { AST::TypeName.non_nil(it) }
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
              return upper unless [type_name, other].any? { it == :nil || AST::TypeName.nilable?(it) }

              AST::TypeName.nilable(upper)
            end

            # The jumps that are never reached give their types to a method or a block that ends in some other way. One
            # that nothing reached ends never completes, whatever types those jumps have.
            def jump_types(body_type, jumps)
              body_type == :never && jumps.none?(&:reached) ? [] : jumps.map(&:type)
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

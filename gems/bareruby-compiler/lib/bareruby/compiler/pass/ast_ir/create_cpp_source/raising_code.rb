# frozen_string_literal: true

require_relative "cpp_types"
require_relative "node_queries"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # RaisingCode tells which parts of the program an exception can leave and the classes of these exceptions.
          class RaisingCode
            include CppTypes
            include NodeQueries

            def initialize(root)
              @failures = root.failures.reject { it.body_scope.body.before.failure_class }
              @definitions = {}.compare_by_identity
              find_definitions(root)
            end

            # An exception that a rescue clause inside the node takes counts too.
            def raises?(node) = raising?(node) || nodes_in_frame(node).any? { raising?(it) }

            def calls_raising?(node) = callees(node).any? { @definitions.key?(it) }

            # Tells whether an exception of something other than the failures can leave the node.
            def raises_besides?(node, failures)
              return true if node.is_a?(AST::RaiseExceptionNode) || calls_raising?(node)

              others = failures_of(node) - failures
              others.any? { @failures.include?(it.callee) } || nodes_in_frame(node).any? { raising?(it) }
            end

            # The classes of the exceptions that leave the definition. A raise without an argument gives :current, since
            # the exception that it raises again may be one that a caller handles.
            def raised_classes(definition)
              @raised_classes ||= find_raised_classes
              @raised_classes.fetch(definition, [])
            end

            private

            def find_definitions(root)
              natives, written = root.each_descendant.select(&:frame?).partition { native?(it) }
              [*natives.select { it.raises.any? }, *@failures].each { @definitions[it] = true }
              find_raising(written.map { [it, nodes_in_frame(it)] })
            end

            # A definition whose code calls a definition that raises raises too.
            def find_raising(definitions)
              raising, others = definitions.partition { |_, nodes| nodes.any? { raising?(it) } }
              raising.map(&:first).each { @definitions[it] = true }
              find_raising(others) if raising.any?
            end

            def native?(node) = node.is_a?(AST::MethodDefinitionNode) && node.kind == :native_def

            def raising?(node)
              return false if node.completes.nil?
              return true if node.is_a?(AST::RaiseExceptionNode)

              calls_raising?(node) || failures_of(node).any? { @failures.include?(it.callee) }
            end

            def callees(node)
              many = node.respond_to?(:callees) ? node.callees : []
              one = %i[callee nil_callee].filter_map { node.public_send(it) if node.respond_to?(it) }
              paths = node.sub_code_blocks[:nil_argument_paths]
              [*many, *one, *paths&.filter_map(&:callee)]
            end

            # A definition raises what the definitions that it calls raise, so the search repeats until nothing is new.
            def find_raised_classes
              sources = @definitions.to_h { |definition, _| [definition, sources(definition)] }
              @raised_classes = @definitions.transform_values { [] }.compare_by_identity
              loop do
                known = @raised_classes.values.sum(&:size)
                sources.each { |definition, entries| @raised_classes[definition] |= classes_from(entries) }
                return @raised_classes if @raised_classes.values.sum(&:size) == known
              end
            end

            def classes_from(sources)
              sources.flat_map do |source, rescued|
                (source.is_a?(Symbol) ? [source] : @raised_classes.fetch(source, [])) - rescued
              end
            end

            # Each source is a class that the definition raises or a definition that it calls, with the classes that the
            # rescue clauses around it take.
            def sources(definition)
              return definition.raises.map { [class_name(it.type), []] } if native?(definition)
              return sources_in(definition, []).uniq unless @failures.include?(definition)

              # The initialize of the exception may end with another one.
              raise_node = definition.body_scope.body.before
              [raise_node.exception_class, raise_node.callee].map { [it, []] }
            end

            def sources_in(node, rescued)
              node.sub_code_blocks.flat_map do |name, terminal|
                taken = name == :statements && node.is_a?(AST::BeginNode) ? [*rescued, *rescued_classes(node)] : rescued
                nodes = terminal.reject(&:frame?)
                nodes.flat_map { |child| [*sources_of(child).map { [it, taken] }, *sources_in(child, taken)] }
              end
            end

            # Each rescue clause takes the exceptions of one class.
            def rescued_classes(begin_node) = begin_node.rescue_clauses.map(&:exception_class)

            def sources_of(node)
              return [] if node.completes.nil?

              called = [*callees(node), *failures_of(node).map(&:callee)]
              node.is_a?(AST::RaiseExceptionNode) ? [*called, raised_class(node)] : called
            end

            def raised_class(node)
              return node.exception_class if node.exception_class

              node.arguments.none? ? :current : non_nil_type(chain_type(chain(node.arguments).first.value))
            end

            def nodes_in_frame(node)
              children = node.sub_code_blocks.each_value.flat_map(&:to_a)
              children.flat_map { it.frame? ? [] : [it, *nodes_in_frame(it)] }
            end
          end
        end
      end
    end
  end
end

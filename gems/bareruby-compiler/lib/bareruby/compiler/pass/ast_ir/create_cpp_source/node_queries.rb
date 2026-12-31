# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # Reads the nodes for the classes that write main.cpp. The methods read their arguments alone and no instance
          # variable of the class that includes this module, which also includes CppTypes.
          module NodeQueries
            # A declaration in a chain is not one of the statements or elements of the chain.
            DECLARATIONS = [AST::VariableDefinitionNode, AST::ExceptionRegionNode, AST::EnvironmentNode].freeze
            ARRAY_AND_RANGE_LITERALS = [AST::ArrayNode, AST::RangeNode].freeze
            CREATIONS = [
              *ARRAY_AND_RANGE_LITERALS, AST::NewInstanceNode, AST::RaiseExceptionNode, AST::InterpolatedStringNode
            ].freeze

            private

            # The writer reads the chains of the whole tree many times and most of them are empty, so an empty chain
            # returns first and the test of a node is a lookup of its class.
            def chain(terminal)
              return [] if terminal.empty?

              terminal.reject { DECLARATIONS.include?(it.class) }
            end

            def variables(terminal) = terminal.grep(AST::VariableDefinitionNode)

            def any_kind?(node, classes) = classes.any? { node.is_a?(it) }

            def class_name(type) = AST::TypeName.class_of_singleton(type)

            def parameters(method) = [*chain(method.positional_parameters), *chain(method.keyword_parameters)]

            def block_variable(method) = chain(method.block_parameter).map(&:variable)

            def native?(method) = method.kind == :native_def

            # TraceReachableCode did not visit the other literals, so the program never makes a Proc of them.
            def literals_of_procs(nodes) = nodes.select { it.block_literal? && !it.completes.nil? }

            # A Proc leads to the environment of its literal and to the environments around it.
            def environments_of_procs(nodes)
              environments = literals_of_procs(nodes).flat_map { enclosing_environments(it.environment) }
              reached = environments.to_h { [it, true] }.compare_by_identity
              nodes.grep(AST::EnvironmentNode).select { reached.key?(it) }
            end

            def enclosing_environments(environment)
              environment ? [environment, *enclosing_environments(environment.outer)] : []
            end

            def block_parameters(binding) = binding.values.keys.reject { valueless?(it.type) }

            # The conditions of a case read the value of the innermost case around them.
            def case_of(subject) = subject.each_ancestor.find { it.is_a?(AST::CaseNode) }

            # A first condition that raises or jumps before its === ends the case, and nothing reads the value.
            def reads_subject?(node)
              chain(node.conditions).first.each_descendant.any? do |inner|
                inner.is_a?(AST::CaseSubjectNode) && inner.completes && case_of(inner).equal?(node)
              end
            end

            def subject_type(node) = chain_type(case_of(node).predicate)

            def failures_of(node) = (terminal = node.sub_code_blocks[:failures]) ? chain(terminal) : []

            # A method that creates an instance only on some of its ways may return nil, but its region never holds nil.
            def instance_type(node) = non_nil_type(node.region.type)

            # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case gives the type of every kind of expression
            def expression_type(node)
              case node
              in AST::IntegerNode then node.value.bit_length < 32 ? :Int32 : :Int64
              in AST::FloatNode then :Float
              in AST::SymbolNode then :Symbol
              in AST::StringNode | AST::InterpolatedStringNode then :String
              in AST::TrueNode | AST::FalseNode then :Bool
              in AST::NilNode | AST::MethodDefinitionNode then :nil
              in AST::LocalVariableReadNode | AST::IfNode | AST::CaseNode | AST::AndNode | AST::OrNode |
                 AST::WhileNode | AST::UntilNode | AST::StatementsNode | AST::ConstantReadNode |
                 AST::GlobalVariableReadNode | AST::ClassVariableReadNode | AST::InstanceVariableReadNode |
                 AST::AndWriteNode | AST::OrWriteNode | AST::CallNode | AST::SuperNode | AST::YieldNode |
                 AST::ProcCallNode | AST::ClassNode | AST::ModuleNode | AST::SingletonClassNode | AST::ArrayNode |
                 AST::RangeNode | AST::BeginNode
                node.type
              in AST::CaseSubjectNode then subject_type(node)
              in AST::PrimitiveCallNode then primitive_type(node)
              in AST::WriteNode then chain_type(node.value)
              in AST::ReturnNode then :never
              in AST::NewInstanceNode then instance_type(node)
              # Every Proc has the same C++ type, so this type leaves out the parameters and the value.
              in AST::LambdaNode then :"Proc[]"
              end
            end

            def chain_type(terminal) = terminal.after.terminal? ? :nil : expression_type(terminal.before)

            def nil_path(node) = call_path(node, node.nil_callee)

            def call_path(node, callee)
              variables = argument_variables(callee, passed_arguments(node).map(&:name)) if callee
              [callee, variables] if variables
            end

            # The tree tells the parameters of the arguments for the method of the other way only.
            def argument_variables(callee, names)
              positional = positional_variables(callee, names.count(nil))
              keywords = keyword_variables(callee, names.compact)
              names.map { |name| name ? keywords.fetch(name) : positional.shift } if positional && keywords
            end

            def positional_variables(callee, count)
              parameters = chain(callee.positional_parameters)
              optional = parameters.select { default?(it) }
              omitted = parameters.size - count
              (parameters - optional.last(omitted)).map(&:variable) if omitted.between?(0, optional.size)
            end

            def keyword_variables(callee, names)
              parameters = chain(callee.keyword_parameters)
              required = parameters.reject { default?(it) }.map { it.variable.name }
              variables = parameters.to_h { [it.variable.name, it.variable] }
              variables if (names - variables.keys).empty? && (required - names).empty?
            end

            def default?(parameter) = !parameter.value.after.terminal?

            # A raise takes a class before the argument that it passes to initialize.
            def passed_arguments(node)
              arguments = chain(node.arguments)
              node.is_a?(AST::RaiseExceptionNode) ? arguments.drop(1) : arguments
            end

            def primitive_type(node)
              case node.name
              in :array_length | :pointer_size then :Int32
              in :array_element then element_read_type(element_type(node.enclosing_self_variable.type))
              in :array_store then chain_type(node.arguments.before.value)
              end
            end

            # An index outside the array reads nil.
            def element_read_type(type)
              %i[never nil].include?(type) ? :nil : AST::TypeName.nilable(type)
            end
          end
        end
      end
    end
  end
end

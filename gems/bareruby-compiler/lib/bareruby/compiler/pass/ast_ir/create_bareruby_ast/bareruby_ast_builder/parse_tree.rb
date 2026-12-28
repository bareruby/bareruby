# frozen_string_literal: true

require "prism"
require_relative "../../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          class BareRubyASTBuilder
            # ParseTree stays one class instead of one per group of syntax,
            # so it grows with each syntax the language accepts.
            class ParseTree # rubocop:disable Metrics/ClassLength
              def initialize(bareruby_ast, path, prism_program)
                @bareruby_ast = bareruby_ast
                @path = path
                @prism_program = prism_program
                @scopes = []
                @jump_targets = []
                @namespaces = {}.compare_by_identity
              end

              def program_node
                @program_node ||= begin
                  span = span(@prism_program.location)
                  program = Compiler::ASTIR::BareRubyAST::ProgramNode.new(span:, path: @path)
                  scope = scope_node(span, @prism_program.locals, with_self: true)
                  @scopes << scope
                  statements(@prism_program.statements).each { scope.body.insert_before(it) }
                  @scopes.pop
                  program.scope.insert_before(scope)
                  program
                end
              end

              private

              # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every Prism node kind
              # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every Prism node kind
              def node(prism_node)
                span = span(prism_node.location)
                case prism_node
                in Prism::NilNode then Compiler::ASTIR::BareRubyAST::NilNode.new(span:)
                in Prism::TrueNode then Compiler::ASTIR::BareRubyAST::TrueNode.new(span:)
                in Prism::FalseNode then Compiler::ASTIR::BareRubyAST::FalseNode.new(span:)
                in Prism::SelfNode
                  variable = self_variable
                  Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
                in Prism::IntegerNode[value:] then Compiler::ASTIR::BareRubyAST::IntegerNode.new(span:, value:)
                in Prism::FloatNode
                  Compiler::ASTIR::BareRubyAST::FloatNode.new(span:, value: prism_node.slice.delete("_").freeze)
                in Prism::StringNode[unescaped:]
                  Compiler::ASTIR::BareRubyAST::StringNode.new(span:, value: unescaped.b.freeze)
                in Prism::SymbolNode[unescaped:]
                  Compiler::ASTIR::BareRubyAST::SymbolNode.new(span:, value: unescaped.to_sym)
                in Prism::InterpolatedStringNode[parts:]
                  flat_parts = []
                  parts.each do |part|
                    case part
                    in Prism::InterpolatedStringNode then flat_parts.concat(part.parts)
                    else flat_parts << part
                    end
                  end
                  if flat_parts.all?(Prism::StringNode)
                    value = flat_parts.map(&:unescaped).join.b.freeze
                    Compiler::ASTIR::BareRubyAST::StringNode.new(span:, value:)
                  else
                    interpolated_string = Compiler::ASTIR::BareRubyAST::InterpolatedStringNode.new(span:)
                    flat_parts.each { interpolated_string.parts.insert_before(node(it)) }
                    interpolated_string
                  end
                in Prism::EmbeddedStatementsNode[statements: embedded_statements]
                  embedded = Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode.new(span:)
                  statements(embedded_statements).each { embedded.body.insert_before(it) }
                  embedded
                in Prism::EmbeddedVariableNode[variable:] then node(variable)
                in Prism::ArrayNode[elements:]
                  array = Compiler::ASTIR::BareRubyAST::ArrayNode.new(span:)
                  elements.each { array.elements.insert_before(node(it)) }
                  array
                in Prism::RangeNode[left:, right:]
                  range = Compiler::ASTIR::BareRubyAST::RangeNode.new(span:, exclude_end: prism_node.exclude_end?)
                  statements(left).each { range.left.insert_before(it) }
                  statements(right).each { range.right.insert_before(it) }
                  range
                in Prism::LocalVariableReadNode[name:, depth:]
                  variable = local_variable(name, depth)
                  Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
                in Prism::InstanceVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode.new(span:, name:)
                in Prism::ClassVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::ClassVariableReadNode.new(span:, name:)
                in Prism::GlobalVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode.new(span:, name:)
                in Prism::ConstantReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::ConstantReadNode.new(span:, name:, qualified: false)
                in Prism::ConstantPathNode[parent:, name:]
                  constant = Compiler::ASTIR::BareRubyAST::ConstantReadNode.new(span:, name:, qualified: true)
                  statements(parent).each { constant.receiver.insert_before(it) }
                  constant
                in Prism::LocalVariableWriteNode | Prism::InstanceVariableWriteNode | Prism::ClassVariableWriteNode |
                   Prism::GlobalVariableWriteNode | Prism::ConstantWriteNode | Prism::ConstantPathWriteNode
                  write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::CallNode if prism_node.attribute_write?
                  write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.arguments.arguments.last).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableOperatorWriteNode | Prism::InstanceVariableOperatorWriteNode |
                   Prism::ClassVariableOperatorWriteNode | Prism::GlobalVariableOperatorWriteNode |
                   Prism::ConstantOperatorWriteNode | Prism::ConstantPathOperatorWriteNode |
                   Prism::CallOperatorWriteNode | Prism::IndexOperatorWriteNode
                  binary_operator = prism_node.binary_operator
                  write = Compiler::ASTIR::BareRubyAST::OperatorWriteNode.new(span:, binary_operator:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableOrWriteNode | Prism::InstanceVariableOrWriteNode |
                   Prism::ClassVariableOrWriteNode | Prism::GlobalVariableOrWriteNode |
                   Prism::ConstantOrWriteNode | Prism::ConstantPathOrWriteNode |
                   Prism::CallOrWriteNode | Prism::IndexOrWriteNode
                  write = Compiler::ASTIR::BareRubyAST::OrWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableAndWriteNode | Prism::InstanceVariableAndWriteNode |
                   Prism::ClassVariableAndWriteNode | Prism::GlobalVariableAndWriteNode |
                   Prism::ConstantAndWriteNode | Prism::ConstantPathAndWriteNode |
                   Prism::CallAndWriteNode | Prism::IndexAndWriteNode
                  write = Compiler::ASTIR::BareRubyAST::AndWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive],
                                   name: :native_def | :builtin_def => kind,
                                   arguments: Prism::ArgumentsNode[arguments: [method_name, options]]]
                  option_values = options.elements.to_h { [it.key.unescaped.to_sym, it.value] }
                  type_nodes = [option_values[:returns], *option_values[:parameters].elements.map(&:value)]
                  type_names = []
                  type_nodes.each do |type_node|
                    case type_node
                    in Prism::ConstantReadNode | Prism::CallNode then type_names << type_node.name
                    in Prism::ConstantPathNode then type_names << type_node.full_name.to_sym
                    in Prism::NilNode then type_names << :nil
                    end
                  end
                  returns, *parameter_types = type_names
                  scope = scope_node(span, [], with_self: true)
                  parameter_nodes = []
                  option_values[:parameters].elements.zip(parameter_types).each do |assoc, type|
                    key = assoc.key.unescaped.to_sym
                    if key == :self
                      scope.variables.after.type = type
                    else
                      variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: key)
                      variable.type = type
                      scope.variables.insert_before(variable)
                      assoc_span = span(assoc.location)
                      parameter_nodes << Compiler::ASTIR::BareRubyAST::ParameterNode.new(span: assoc_span, variable:)
                    end
                  end
                  return_variable = return_variable(scope)
                  return_variable.type = returns
                  name = method_name.unescaped.to_sym
                  function = option_values[:function]&.unescaped&.to_sym
                  namespace = option_values[:namespace]&.unescaped || @namespaces[@scopes.last] if kind == :native_def
                  definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(
                    span:, name:, kind:, function:, namespace:, forwarding: false, return_variable:
                  )
                  parameter_nodes.each { definition.positional_parameters.insert_before(it) }
                  option_values[:raises]&.elements&.each { definition.raises.insert_before(node(it)) }
                  definition.body.insert_before(scope)
                  definition
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive], name: :new_instance, arguments:]
                  forwarding = (arguments in Prism::ArgumentsNode[arguments: [*, Prism::ForwardingArgumentsNode]])
                  new_instance = Compiler::ASTIR::BareRubyAST::NewInstanceNode.new(span:, forwarding:)
                  arguments(arguments).each { new_instance.arguments.insert_before(it) }
                  new_instance.block.insert_before(node(arguments.arguments.last)) if forwarding
                  new_instance
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive], name: :proc_call, arguments:]
                  forwarding = (arguments in Prism::ArgumentsNode[arguments: [*, Prism::ForwardingArgumentsNode]])
                  proc_call = Compiler::ASTIR::BareRubyAST::ProcCallNode.new(span:, forwarding:)
                  arguments(arguments).each { proc_call.arguments.insert_before(it) }
                  proc_call.block.insert_before(node(arguments.arguments.last)) if forwarding
                  proc_call
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive], name: :raise_exception,
                                   arguments:]
                  forwarding = (arguments in Prism::ArgumentsNode[arguments: [*, Prism::ForwardingArgumentsNode]])
                  raise_exception = Compiler::ASTIR::BareRubyAST::RaiseExceptionNode.new(span:, forwarding:)
                  arguments(arguments).each { raise_exception.arguments.insert_before(it) }
                  raise_exception
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive], name:, arguments:]
                  primitive_call = Compiler::ASTIR::BareRubyAST::PrimitiveCallNode.new(span:, name:)
                  arguments(arguments).each { primitive_call.arguments.insert_before(it) }
                  primitive_call
                in Prism::ClassNode[constant_path:, superclass:, body:, locals:]
                  definition = Compiler::ASTIR::BareRubyAST::ClassNode.new(span:)
                  statements(constant_path).each { definition.constant_path.insert_before(it) }
                  statements(superclass).each { definition.superclass.insert_before(it) }
                  scope = scope_node(span, locals, with_self: true)
                  @scopes << scope
                  statements(body).each { scope.body.insert_before(it) }
                  @scopes.pop
                  definition.body.insert_before(scope)
                  definition
                in Prism::ModuleNode[constant_path:, body:, locals:]
                  definition = Compiler::ASTIR::BareRubyAST::ModuleNode.new(span:)
                  statements(constant_path).each { definition.constant_path.insert_before(it) }
                  scope = scope_node(span, locals, with_self: true)
                  @scopes << scope
                  statements(body).each { scope.body.insert_before(it) }
                  @scopes.pop
                  definition.body.insert_before(scope)
                  definition
                in Prism::SingletonClassNode[expression:, body:, locals:]
                  definition = Compiler::ASTIR::BareRubyAST::SingletonClassNode.new(span:)
                  statements(expression).each { definition.expression.insert_before(it) }
                  scope = scope_node(span, locals, with_self: true)
                  @scopes << scope
                  statements(body).each { scope.body.insert_before(it) }
                  @scopes.pop
                  definition.body.insert_before(scope)
                  definition
                in Prism::DefNode[receiver:, name:, parameters:, body:, locals:]
                  forwarding = (parameters in Prism::ParametersNode[keyword_rest: Prism::ForwardingParameterNode])
                  scope = scope_node(span, locals, with_self: true)
                  return_variable = return_variable(scope)
                  definition = Compiler::ASTIR::BareRubyAST::MethodDefinitionNode.new(
                    span:, name:, kind: :def, function: nil, namespace: nil, forwarding:, return_variable:
                  )
                  statements(receiver).each { definition.receiver.insert_before(it) }
                  definition.body.insert_before(scope)
                  @jump_targets << definition
                  parameter_nodes = parameters(parameters, scope)
                  parameter_nodes[:positional_parameters].each { definition.positional_parameters.insert_before(it) }
                  parameter_nodes[:keyword_parameters].each { definition.keyword_parameters.insert_before(it) }
                  parameter_nodes[:block_parameter].each { definition.block_parameter.insert_before(it) }
                  default_values(parameters, parameter_nodes, scope)
                  @scopes << scope
                  statements(body).each { scope.body.insert_before(it) }
                  @scopes.pop
                  @jump_targets.pop
                  definition
                in Prism::BlockParameterNode[name: nil]
                  variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
                  @scopes.last.variables.insert_before(variable)
                  Compiler::ASTIR::BareRubyAST::ParameterNode.new(span:, variable:)
                in Prism::RequiredParameterNode | Prism::OptionalParameterNode | Prism::RequiredKeywordParameterNode |
                   Prism::OptionalKeywordParameterNode | Prism::BlockParameterNode
                  variable = local_variable(prism_node.name, 0)
                  Compiler::ASTIR::BareRubyAST::ParameterNode.new(span:, variable:)
                in Prism::IfNode[predicate:, statements: if_statements, subsequent:]
                  if_node = Compiler::ASTIR::BareRubyAST::IfNode.new(span:)
                  statements(predicate).each { if_node.predicate.insert_before(it) }
                  statements(if_statements).each { if_node.statements.insert_before(it) }
                  statements(subsequent).each { if_node.subsequent.insert_before(it) }
                  if_node
                in Prism::UnlessNode[predicate:, statements: unless_statements, else_clause:]
                  unless_node = Compiler::ASTIR::BareRubyAST::UnlessNode.new(span:)
                  statements(predicate).each { unless_node.predicate.insert_before(it) }
                  statements(unless_statements).each { unless_node.statements.insert_before(it) }
                  statements(else_clause).each { unless_node.else_clause.insert_before(it) }
                  unless_node
                in Prism::CaseNode[predicate:, conditions:, else_clause:]
                  case_node = Compiler::ASTIR::BareRubyAST::CaseNode.new(span:)
                  statements(predicate).each { case_node.predicate.insert_before(it) }
                  conditions.each do |prism_when|
                    when_node = Compiler::ASTIR::BareRubyAST::WhenNode.new(span: span(prism_when.location))
                    prism_when.conditions.each do |prism_condition|
                      condition = node(prism_condition)
                      if predicate
                        condition_span = condition.span
                        call = Compiler::ASTIR::BareRubyAST::CallNode.new(
                          span: condition_span, name: :===, safe_navigation: false, forwarding: false,
                          attribute_write: false
                        )
                        call.receiver.insert_before(condition)
                        argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span: condition_span, name: nil)
                        subject = Compiler::ASTIR::BareRubyAST::CaseSubjectNode.new(span: condition_span)
                        argument.value.insert_before(subject)
                        call.arguments.insert_before(argument)
                        condition = call
                      end
                      when_node.conditions.insert_before(condition)
                    end
                    statements(prism_when.statements).each { when_node.statements.insert_before(it) }
                    case_node.conditions.insert_before(when_node)
                  end
                  statements(else_clause).each { case_node.else_clause.insert_before(it) }
                  case_node
                in Prism::AndNode[left:, right:]
                  and_node = Compiler::ASTIR::BareRubyAST::AndNode.new(span:)
                  statements(left).each { and_node.left.insert_before(it) }
                  statements(right).each { and_node.right.insert_before(it) }
                  and_node
                in Prism::OrNode[left:, right:]
                  or_node = Compiler::ASTIR::BareRubyAST::OrNode.new(span:)
                  statements(left).each { or_node.left.insert_before(it) }
                  statements(right).each { or_node.right.insert_before(it) }
                  or_node
                in Prism::WhileNode[predicate:, statements: loop_statements]
                  begin_modifier = prism_node.begin_modifier?
                  while_node = Compiler::ASTIR::BareRubyAST::WhileNode.new(span:, begin_modifier:)
                  @jump_targets << while_node
                  statements(predicate).each { while_node.predicate.insert_before(it) }
                  statements(loop_statements).each { while_node.statements.insert_before(it) }
                  @jump_targets.pop
                  while_node
                in Prism::UntilNode[predicate:, statements: loop_statements]
                  begin_modifier = prism_node.begin_modifier?
                  until_node = Compiler::ASTIR::BareRubyAST::UntilNode.new(span:, begin_modifier:)
                  @jump_targets << until_node
                  statements(predicate).each { until_node.predicate.insert_before(it) }
                  statements(loop_statements).each { until_node.statements.insert_before(it) }
                  @jump_targets.pop
                  until_node
                in Prism::ForNode[index: Prism::LocalVariableTargetNode[name:, depth:], collection:,
                                  statements: loop_statements]
                  for_node = Compiler::ASTIR::BareRubyAST::ForNode.new(span:, variable: local_variable(name, depth))
                  statements(collection).each { for_node.collection.insert_before(it) }
                  @jump_targets << for_node
                  statements(loop_statements).each { for_node.statements.insert_before(it) }
                  @jump_targets.pop
                  for_node
                in Prism::BreakNode[arguments:]
                  target = jump_target(prism_node)
                  break_node = Compiler::ASTIR::BareRubyAST::BreakNode.new(span:, target:)
                  statements(arguments).each { break_node.value.insert_before(it) }
                  break_node
                in Prism::NextNode[arguments:]
                  target = jump_target(prism_node)
                  next_node = Compiler::ASTIR::BareRubyAST::NextNode.new(span:, target:)
                  statements(arguments).each { next_node.value.insert_before(it) }
                  next_node
                in Prism::ReturnNode[arguments:]
                  target = jump_target(prism_node)
                  return_node = Compiler::ASTIR::BareRubyAST::ReturnNode.new(span:, target:)
                  statements(arguments).each { return_node.value.insert_before(it) }
                  return_node
                in Prism::RetryNode
                  target = jump_target(prism_node)
                  crossed = @jump_targets.reverse.take_while { !it.equal?(target) }
                  invalid = crossed.any? do |crossed_node|
                    crossed_node in Compiler::ASTIR::BareRubyAST::BlockNode | Compiler::ASTIR::BareRubyAST::LambdaNode |
                                    Compiler::ASTIR::BareRubyAST::ForNode | Compiler::ASTIR::BareRubyAST::EnsureNode
                  end
                  raise Compiler::Error, "#{@path}:#{span.start_line}: Invalid retry" if invalid

                  Compiler::ASTIR::BareRubyAST::RetryNode.new(span:, target:)
                in Prism::ParenthesesNode | Prism::BeginNode[rescue_clause: nil, ensure_clause: nil]
                  statements_node = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span:)
                  statements(prism_node).each { statements_node.body.insert_before(it) }
                  statements_node
                in Prism::BeginNode[statements: begin_statements, rescue_clause:, else_clause:, ensure_clause:]
                  begin_node = Compiler::ASTIR::BareRubyAST::BeginNode.new(span:, else_present: !else_clause.nil?)
                  statements(begin_statements).each { begin_node.statements.insert_before(it) }
                  prism_rescue = rescue_clause
                  @jump_targets << begin_node
                  while prism_rescue
                    begin_node.rescue_clauses.insert_before(node(prism_rescue))
                    prism_rescue = prism_rescue.subsequent
                  end
                  @jump_targets.pop
                  statements(else_clause).each { begin_node.else_clause.insert_before(it) }
                  if ensure_clause
                    ensure_node = Compiler::ASTIR::BareRubyAST::EnsureNode.new(span: span(ensure_clause.location))
                    @jump_targets << ensure_node
                    statements(ensure_clause).each { ensure_node.statements.insert_before(it) }
                    @jump_targets.pop
                    begin_node.ensure_clause.insert_before(ensure_node)
                  end
                  begin_node
                in Prism::RescueNode[exceptions:, reference:, statements: rescue_statements]
                  variable = (local_variable(reference.name, reference.depth) if reference)
                  rescue_node = Compiler::ASTIR::BareRubyAST::RescueNode.new(span:, variable:)
                  exceptions.each { rescue_node.exceptions.insert_before(node(it)) }
                  statements(rescue_statements).each { rescue_node.statements.insert_before(it) }
                  rescue_node
                in Prism::RescueModifierNode[expression:, rescue_expression:]
                  rescue_modifier = Compiler::ASTIR::BareRubyAST::RescueModifierNode.new(span:)
                  statements(expression).each { rescue_modifier.expression.insert_before(it) }
                  @jump_targets << rescue_modifier
                  statements(rescue_expression).each { rescue_modifier.rescue_expression.insert_before(it) }
                  @jump_targets.pop
                  rescue_modifier
                in Prism::CallNode[name:, receiver:, arguments:, block:]
                  safe_navigation = prism_node.safe_navigation?
                  forwarding = (arguments in Prism::ArgumentsNode[arguments: [*, Prism::ForwardingArgumentsNode]])
                  in_method = @jump_targets.any?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                  block_parameter if name == :block_given? && receiver.nil? && in_method
                  call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name:, safe_navigation:, forwarding:,
                                                                    attribute_write: false)
                  receiver_statements(receiver).each { call.receiver.insert_before(it) }
                  arguments(arguments).each { call.arguments.insert_before(it) }
                  statements(block).each { call.block.insert_before(it) }
                  call.block.insert_before(node(arguments.arguments.last)) if forwarding
                  call
                in Prism::BlockNode[parameters:, body:, locals:]
                  trailing_comma = (parameters&.parameters&.rest in Prism::ImplicitRestNode)
                  scope = scope_node(span, locals, with_self: false)
                  return_variable = return_variable(scope)
                  block = Compiler::ASTIR::BareRubyAST::BlockNode.new(span:, trailing_comma:, return_variable:)
                  parameter_nodes = parameters(parameters, scope)
                  parameter_nodes[:positional_parameters].each { block.positional_parameters.insert_before(it) }
                  parameter_nodes[:keyword_parameters].each { block.keyword_parameters.insert_before(it) }
                  parameter_nodes[:block_parameter].each { block.block_parameter.insert_before(it) }
                  default_values(parameters, parameter_nodes, scope)
                  @scopes << scope
                  @jump_targets << block
                  statements(body).each { scope.body.insert_before(it) }
                  @jump_targets.pop
                  @scopes.pop
                  block.body.insert_before(scope)
                  block
                in Prism::LambdaNode[parameters:, body:, locals:]
                  scope = scope_node(span, locals, with_self: false)
                  return_variable = return_variable(scope)
                  lambda_node = Compiler::ASTIR::BareRubyAST::LambdaNode.new(span:, return_variable:)
                  parameter_nodes = parameters(parameters, scope)
                  parameter_nodes[:positional_parameters].each { lambda_node.positional_parameters.insert_before(it) }
                  parameter_nodes[:keyword_parameters].each { lambda_node.keyword_parameters.insert_before(it) }
                  parameter_nodes[:block_parameter].each { lambda_node.block_parameter.insert_before(it) }
                  default_values(parameters, parameter_nodes, scope)
                  @scopes << scope
                  @jump_targets << lambda_node
                  statements(body).each { scope.body.insert_before(it) }
                  @jump_targets.pop
                  @scopes.pop
                  lambda_node.body.insert_before(scope)
                  lambda_node
                in Prism::BlockArgumentNode[expression: nil] | Prism::ForwardingArgumentsNode
                  block_argument = Compiler::ASTIR::BareRubyAST::BlockArgumentNode.new(span:)
                  read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable: block_parameter)
                  block_argument.expression.insert_before(read)
                  block_argument
                in Prism::BlockArgumentNode[expression:]
                  block_argument = Compiler::ASTIR::BareRubyAST::BlockArgumentNode.new(span:)
                  statements(expression).each { block_argument.expression.insert_before(it) }
                  block_argument
                in Prism::SuperNode[arguments:, block:]
                  forwarding = (arguments in Prism::ArgumentsNode[arguments: [*, Prism::ForwardingArgumentsNode]])
                  in_method = @jump_targets.any?(Compiler::ASTIR::BareRubyAST::MethodDefinitionNode)
                  block_parameter if block.nil? && in_method
                  super_node = Compiler::ASTIR::BareRubyAST::SuperNode.new(span:, forwarding:)
                  arguments(arguments).each { super_node.arguments.insert_before(it) }
                  statements(block).each { super_node.block.insert_before(it) }
                  super_node
                in Prism::ForwardingSuperNode[block:]
                  method_definition = @jump_targets.rfind { it in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode }
                  forwarding = method_definition&.forwarding || false
                  block_parameter if block.nil? && method_definition
                  super_node = Compiler::ASTIR::BareRubyAST::SuperNode.new(span:, forwarding:)
                  parameter_chains = [method_definition&.positional_parameters,
                                      method_definition&.keyword_parameters].compact
                  parameter_chains.each do |terminal_node|
                    keyword = terminal_node.equal?(method_definition.keyword_parameters)
                    parameter = terminal_node.after
                    until parameter.terminal?
                      variable = parameter.variable
                      argument_name = (variable.name if keyword)
                      argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name: argument_name)
                      read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
                      argument.value.insert_before(read)
                      super_node.arguments.insert_before(argument)
                      parameter = parameter.after
                    end
                  end
                  statements(block).each { super_node.block.insert_before(it) }
                  super_node
                in Prism::YieldNode[arguments:]
                  variable = block_parameter
                  yield_node = Compiler::ASTIR::BareRubyAST::YieldNode.new(span:, block_parameter: variable)
                  arguments(arguments).each { yield_node.arguments.insert_before(it) }
                  yield_node
                in Prism::AssocNode[key: Prism::SymbolNode[unescaped:], value:]
                  name = unescaped.to_sym
                  argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span:, name:)
                  statements(value).each { argument.value.insert_before(it) }
                  argument
                end
              end

              # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/MethodLength -- one case covers every form that holds statements
              def statements(prism_node)
                case prism_node
                in nil then []
                in Prism::StatementsNode[body:] then body.flat_map { statements(it) }
                in Prism::ElseNode | Prism::EnsureNode then statements(prism_node.statements)
                in Prism::ParenthesesNode[body:] then statements(body)
                in Prism::BeginNode[statements: begin_statements, rescue_clause: nil, ensure_clause: nil]
                  statements(begin_statements)
                in Prism::ArgumentsNode[arguments: [argument]] then statements(argument)
                in Prism::CallNode[receiver: Prism::ConstantReadNode[name: :Primitive], name: :namespace=,
                                   arguments: Prism::ArgumentsNode[arguments: [Prism::StringNode => namespace]]]
                  @namespaces[@scopes.last] = namespace.unescaped
                  []
                else [node(prism_node)]
                end
              end

              # Not used for the target of a compound assignment, because desugaring moves that receiver to the value of
              # a temporary variable, which already runs every statement.
              def receiver_statements(prism_receiver)
                nodes = statements(prism_receiver)
                return nodes if prism_receiver.nil? || nodes.one?

                statements_node = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span: span(prism_receiver.location))
                nodes.each { statements_node.body.insert_before(it) }
                [statements_node]
              end

              def arguments(prism_arguments)
                argument_nodes = []
                prism_arguments&.arguments&.each do |prism_argument|
                  next argument_nodes.concat(prism_argument.elements.map { node(it) }) if prism_argument in Prism::KeywordHashNode
                  next if prism_argument in Prism::ForwardingArgumentsNode

                  argument_span = span(prism_argument.location)
                  argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span: argument_span, name: nil)
                  argument.value.insert_before(node(prism_argument))
                  argument_nodes << argument
                end
                argument_nodes
              end

              def parameters(prism_parameters, scope_node)
                case prism_parameters
                in nil then { positional_parameters: [], keyword_parameters: [], block_parameter: [] }
                in Prism::BlockParametersNode[parameters:] then parameters(parameters, scope_node)
                in Prism::ParametersNode[requireds:, optionals:, posts:, keywords:, block:]
                  @scopes << scope_node
                  { positional_parameters: [*requireds, *optionals, *posts].map { node(it) },
                    keyword_parameters: keywords.map { node(it) },
                    block_parameter: statements(block) }.tap { @scopes.pop }
                end
              end

              # Not a part of the conversion of each parameter, since a super or a yield in a default value looks for
              # the parameters of the method.
              def default_values(prism_parameters, parameter_nodes, scope_node)
                prism_parameters = prism_parameters.parameters if prism_parameters in Prism::BlockParametersNode
                return unless prism_parameters in Prism::ParametersNode[requireds:, optionals:, posts:, keywords:]

                prism_nodes = [*requireds, *optionals, *posts, *keywords]
                @scopes << scope_node
                prism_nodes.zip(parameter_nodes.values.flatten) do |prism_node, parameter|
                  next unless prism_node in Prism::OptionalParameterNode | Prism::OptionalKeywordParameterNode

                  statements(prism_node.value).each { parameter.value.insert_before(it) }
                end
                @scopes.pop
                nil
              end

              # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every Prism assignment kind
              # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every Prism assignment kind
              def target(prism_node)
                case prism_node
                in Prism::LocalVariableWriteNode | Prism::LocalVariableOperatorWriteNode |
                   Prism::LocalVariableOrWriteNode | Prism::LocalVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  variable = local_variable(prism_node.name, prism_node.depth)
                  Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span:, variable:)
                in Prism::InstanceVariableWriteNode | Prism::InstanceVariableOperatorWriteNode |
                   Prism::InstanceVariableOrWriteNode | Prism::InstanceVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode.new(span:, name:)
                in Prism::ClassVariableWriteNode | Prism::ClassVariableOperatorWriteNode |
                   Prism::ClassVariableOrWriteNode | Prism::ClassVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode.new(span:, name:)
                in Prism::GlobalVariableWriteNode | Prism::GlobalVariableOperatorWriteNode |
                   Prism::GlobalVariableOrWriteNode | Prism::GlobalVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode.new(span:, name:)
                in Prism::ConstantWriteNode | Prism::ConstantOperatorWriteNode |
                   Prism::ConstantOrWriteNode | Prism::ConstantAndWriteNode
                  span = span(prism_node.name_loc)
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::ConstantTargetNode.new(span:, name:, qualified: false)
                in Prism::ConstantPathWriteNode | Prism::ConstantPathOperatorWriteNode |
                   Prism::ConstantPathOrWriteNode | Prism::ConstantPathAndWriteNode
                  path = prism_node.target
                  span = span(path.location)
                  name = path.name
                  constant = Compiler::ASTIR::BareRubyAST::ConstantTargetNode.new(span:, name:, qualified: true)
                  statements(path.parent).each { constant.receiver.insert_before(it) }
                  constant
                in Prism::CallNode[name: :[]=, receiver:, arguments: Prism::ArgumentsNode[arguments: [*indexes, _]]]
                  span = span(receiver.location.join(prism_node.closing_loc))
                  index = Compiler::ASTIR::BareRubyAST::IndexTargetNode.new(span:)
                  receiver_statements(receiver).each { index.receiver.insert_before(it) }
                  indexes.each do |prism_index|
                    argument_span = span(prism_index.location)
                    argument = Compiler::ASTIR::BareRubyAST::ArgumentNode.new(span: argument_span, name: nil)
                    argument.value.insert_before(node(prism_index))
                    index.arguments.insert_before(argument)
                  end
                  index
                in Prism::CallNode[name:, receiver:, message_loc:]
                  span = span(receiver.location.join(message_loc))
                  safe_navigation = prism_node.safe_navigation?
                  name = name.to_s.delete_suffix("=").to_sym
                  call = Compiler::ASTIR::BareRubyAST::AttributeTargetNode.new(span:, name:, safe_navigation:)
                  receiver_statements(receiver).each { call.receiver.insert_before(it) }
                  call
                in Prism::CallOperatorWriteNode | Prism::CallOrWriteNode | Prism::CallAndWriteNode
                  span = span(prism_node.receiver.location.join(prism_node.message_loc))
                  name = prism_node.read_name
                  safe_navigation = prism_node.safe_navigation?
                  call = Compiler::ASTIR::BareRubyAST::AttributeTargetNode.new(span:, name:, safe_navigation:)
                  statements(prism_node.receiver).each { call.receiver.insert_before(it) }
                  call
                in Prism::IndexOperatorWriteNode | Prism::IndexOrWriteNode | Prism::IndexAndWriteNode
                  span = span(prism_node.receiver.location.join(prism_node.closing_loc))
                  index = Compiler::ASTIR::BareRubyAST::IndexTargetNode.new(span:)
                  statements(prism_node.receiver).each { index.receiver.insert_before(it) }
                  arguments(prism_node.arguments).each { index.arguments.insert_before(it) }
                  index
                end
              end

              def scope_node(span, locals, with_self:)
                scope = Compiler::ASTIR::BareRubyAST::ScopeNode.new(span:)
                if with_self
                  self_definition = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: :self)
                  scope.variables.insert_before(self_definition)
                end
                locals.each do |name|
                  definition = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name:)
                  scope.variables.insert_before(definition)
                end
                scope
              end

              def return_variable(scope_node)
                variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
                scope_node.variables.insert_before(variable)
                variable
              end

              def jump_target(prism_node)
                ast = Compiler::ASTIR::BareRubyAST
                target_classes =
                  case prism_node
                  in Prism::BreakNode | Prism::NextNode
                    [ast::WhileNode, ast::UntilNode, ast::ForNode, ast::BlockNode, ast::LambdaNode]
                  in Prism::ReturnNode then [ast::MethodDefinitionNode, ast::LambdaNode]
                  in Prism::RetryNode then [ast::BeginNode, ast::RescueModifierNode]
                  end
                @jump_targets.rfind { target_classes.include?(it.class) }
              end

              def block_parameter
                method_definition = @jump_targets.rfind { it in Compiler::ASTIR::BareRubyAST::MethodDefinitionNode }
                parameter = method_definition.block_parameter.after
                return parameter.variable unless parameter.terminal?

                variable = Compiler::ASTIR::BareRubyAST::VariableDefinitionNode.new(span: nil, name: nil)
                method_definition.body.after.variables.insert_before(variable)
                parameter = Compiler::ASTIR::BareRubyAST::ParameterNode.new(span: nil, variable:)
                method_definition.block_parameter.insert_before(parameter)
                variable
              end

              def local_variable(name, depth)
                variable = @scopes[-1 - depth].variables.after
                variable = variable.after until variable.name == name
                variable
              end

              def self_variable
                scope = @scopes.rfind { it.variables.after in Compiler::ASTIR::BareRubyAST::VariableDefinitionNode[name: :self] }
                scope.variables.after
              end

              def span(location)
                Compiler::ASTIR::BareRubyAST::Span.new(
                  path: @path,
                  start_offset: location.start_offset, end_offset: location.end_offset,
                  start_line: location.start_line, start_column: location.start_column,
                  end_line: location.end_line, end_column: location.end_column
                )
              end
            end
          end
        end
      end
    end
  end
end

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
              end

              def program_node
                @program_node ||= begin
                  span = span(@prism_program.location)
                  program = Compiler::ASTIR::BareRubyAST::ProgramNode.new(span:, path: @path)
                  @scopes << program
                  statements(@prism_program.statements).each { program.statements.insert_before(it) }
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
                in Prism::SelfNode then Compiler::ASTIR::BareRubyAST::SelfNode.new(span:)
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
                  statements_node = Compiler::ASTIR::BareRubyAST::StatementsNode.new(span:)
                  statements(embedded_statements).each { statements_node.body.insert_before(it) }
                  statements_node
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
                  Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, name:, depth:)
                in Prism::InstanceVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::InstanceVariableReadNode.new(span:, name:)
                in Prism::ClassVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::ClassVariableReadNode.new(span:, name:)
                in Prism::GlobalVariableReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode.new(span:, name:)
                in Prism::ConstantReadNode[name:]
                  Compiler::ASTIR::BareRubyAST::ConstantReadNode.new(span:, name:, lexical_scope: @scopes.last)
                in Prism::ConstantPathNode[parent:, name:]
                  lexical_scope = @scopes.last
                  constant = Compiler::ASTIR::BareRubyAST::ConstantPathNode.new(span:, name:, lexical_scope:)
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
                   Prism::CallOperatorWriteNode | Prism::IndexOperatorWriteNode
                  binary_operator = prism_node.binary_operator
                  write = Compiler::ASTIR::BareRubyAST::CallWriteNode.new(span:, binary_operator:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableOrWriteNode | Prism::InstanceVariableOrWriteNode |
                   Prism::ClassVariableOrWriteNode | Prism::GlobalVariableOrWriteNode |
                   Prism::CallOrWriteNode | Prism::IndexOrWriteNode
                  write = Compiler::ASTIR::BareRubyAST::OrWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableAndWriteNode | Prism::InstanceVariableAndWriteNode |
                   Prism::ClassVariableAndWriteNode | Prism::GlobalVariableAndWriteNode |
                   Prism::CallAndWriteNode | Prism::IndexAndWriteNode
                  write = Compiler::ASTIR::BareRubyAST::AndWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(prism_node.value).each { write.value.insert_before(it) }
                  write
                in Prism::CallNode[name:, receiver:, arguments:]
                  safe_navigation = prism_node.safe_navigation?
                  call = Compiler::ASTIR::BareRubyAST::CallNode.new(span:, name:, safe_navigation:, forwarding: false)
                  statements(receiver).each { call.receiver.insert_before(it) }
                  positionals, keywords = arguments(arguments)
                  positionals.each { call.arguments.insert_before(it) }
                  keywords.each { call.keyword_arguments.insert_before(it) }
                  call
                in Prism::AssocNode[key: Prism::SymbolNode[unescaped:], value:]
                  name = unescaped.to_sym
                  keyword_argument = Compiler::ASTIR::BareRubyAST::KeywordArgumentNode.new(span:, name:)
                  statements(value).each { keyword_argument.value.insert_before(it) }
                  keyword_argument
                end
              end

              def statements(prism_node)
                case prism_node
                in nil then []
                in Prism::StatementsNode[body:] then body.map { node(it) }
                else [node(prism_node)]
                end
              end

              def arguments(prism_arguments)
                case prism_arguments
                in nil then [[], []]
                in Prism::ArgumentsNode[arguments:]
                  positionals = arguments.grep_v(Prism::KeywordHashNode).map { node(it) }
                  keywords = arguments.grep(Prism::KeywordHashNode).flat_map(&:elements).map { node(it) }
                  [positionals, keywords]
                end
              end

              # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity -- one case covers every Prism assignment kind
              # rubocop:disable-next Metrics/MethodLength, Metrics/PerceivedComplexity -- one case covers every Prism assignment kind
              def target(prism_node)
                case prism_node
                in Prism::LocalVariableWriteNode | Prism::LocalVariableOperatorWriteNode |
                   Prism::LocalVariableOrWriteNode | Prism::LocalVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span:, name:, depth: prism_node.depth)
                in Prism::InstanceVariableWriteNode | Prism::InstanceVariableOperatorWriteNode |
                   Prism::InstanceVariableOrWriteNode | Prism::InstanceVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  Compiler::ASTIR::BareRubyAST::InstanceVariableTargetNode.new(span:, name: prism_node.name)
                in Prism::ClassVariableWriteNode | Prism::ClassVariableOperatorWriteNode |
                   Prism::ClassVariableOrWriteNode | Prism::ClassVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  Compiler::ASTIR::BareRubyAST::ClassVariableTargetNode.new(span:, name: prism_node.name)
                in Prism::GlobalVariableWriteNode | Prism::GlobalVariableOperatorWriteNode |
                   Prism::GlobalVariableOrWriteNode | Prism::GlobalVariableAndWriteNode
                  span = span(prism_node.name_loc)
                  Compiler::ASTIR::BareRubyAST::GlobalVariableTargetNode.new(span:, name: prism_node.name)
                in Prism::ConstantWriteNode[name:, name_loc:]
                  span = span(name_loc)
                  Compiler::ASTIR::BareRubyAST::ConstantTargetNode.new(span:, name:, lexical_scope: @scopes.last)
                in Prism::ConstantPathWriteNode[target: Prism::ConstantPathNode[parent:, name:] => path]
                  span = span(path.location)
                  lexical_scope = @scopes.last
                  constant = Compiler::ASTIR::BareRubyAST::ConstantPathTargetNode.new(span:, name:, lexical_scope:)
                  statements(parent).each { constant.receiver.insert_before(it) }
                  constant
                in Prism::CallNode[name: :[]=, receiver:, arguments: Prism::ArgumentsNode[arguments: [*indexes, _]]]
                  span = span(receiver.location.join(prism_node.closing_loc))
                  index = Compiler::ASTIR::BareRubyAST::IndexTargetNode.new(span:)
                  statements(receiver).each { index.receiver.insert_before(it) }
                  indexes.each { index.arguments.insert_before(node(it)) }
                  index
                in Prism::CallNode[name:, receiver:, message_loc:]
                  span = span(receiver.location.join(message_loc))
                  safe_navigation = prism_node.safe_navigation?
                  name = name.to_s.delete_suffix("=").to_sym
                  call = Compiler::ASTIR::BareRubyAST::CallTargetNode.new(span:, name:, safe_navigation:)
                  statements(receiver).each { call.receiver.insert_before(it) }
                  call
                in Prism::CallOperatorWriteNode | Prism::CallOrWriteNode | Prism::CallAndWriteNode
                  span = span(prism_node.receiver.location.join(prism_node.message_loc))
                  name = prism_node.read_name
                  safe_navigation = prism_node.safe_navigation?
                  call = Compiler::ASTIR::BareRubyAST::CallTargetNode.new(span:, name:, safe_navigation:)
                  statements(prism_node.receiver).each { call.receiver.insert_before(it) }
                  call
                in Prism::IndexOperatorWriteNode | Prism::IndexOrWriteNode | Prism::IndexAndWriteNode
                  span = span(prism_node.receiver.location.join(prism_node.closing_loc))
                  index = Compiler::ASTIR::BareRubyAST::IndexTargetNode.new(span:)
                  statements(prism_node.receiver).each { index.receiver.insert_before(it) }
                  positionals, keywords = arguments(prism_node.arguments)
                  positionals.each { index.arguments.insert_before(it) }
                  keywords.each { index.keyword_arguments.insert_before(it) }
                  index
                end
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

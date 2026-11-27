# frozen_string_literal: true

require "prism"
require_relative "../../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          class BareRubyASTBuilder
            class ParseTree
              def initialize(bareruby_ast, path, prism_program)
                @bareruby_ast = bareruby_ast
                @path = path
                @prism_program = prism_program
              end

              def program_node
                @program_node ||= begin
                  span = span(@prism_program.location)
                  program = Compiler::ASTIR::BareRubyAST::ProgramNode.new(span:, path: @path)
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
                in Prism::IntegerNode[value:] then Compiler::ASTIR::BareRubyAST::IntegerNode.new(span:, value:)
                in Prism::FloatNode
                  Compiler::ASTIR::BareRubyAST::FloatNode.new(span:, value: prism_node.slice.delete("_").freeze)
                in Prism::StringNode[unescaped:]
                  Compiler::ASTIR::BareRubyAST::StringNode.new(span:, value: unescaped.b.freeze)
                in Prism::SymbolNode[unescaped:]
                  Compiler::ASTIR::BareRubyAST::SymbolNode.new(span:, value: unescaped.to_sym)
                in Prism::LocalVariableReadNode[name:, depth:]
                  Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, name:, depth:)
                in Prism::LocalVariableWriteNode[value:]
                  write = Compiler::ASTIR::BareRubyAST::WriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableOperatorWriteNode[binary_operator:, value:]
                  write = Compiler::ASTIR::BareRubyAST::CallWriteNode.new(span:, binary_operator:)
                  write.target.insert_before(target(prism_node))
                  statements(value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableOrWriteNode[value:]
                  write = Compiler::ASTIR::BareRubyAST::OrWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(value).each { write.value.insert_before(it) }
                  write
                in Prism::LocalVariableAndWriteNode[value:]
                  write = Compiler::ASTIR::BareRubyAST::AndWriteNode.new(span:)
                  write.target.insert_before(target(prism_node))
                  statements(value).each { write.value.insert_before(it) }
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

              def target(prism_node)
                span = span(prism_node.name_loc)
                case prism_node
                in Prism::LocalVariableWriteNode | Prism::LocalVariableOperatorWriteNode |
                   Prism::LocalVariableOrWriteNode | Prism::LocalVariableAndWriteNode
                  name = prism_node.name
                  Compiler::ASTIR::BareRubyAST::LocalVariableTargetNode.new(span:, name:, depth: prism_node.depth)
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

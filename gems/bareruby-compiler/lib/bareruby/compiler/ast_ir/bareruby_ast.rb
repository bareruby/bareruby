# frozen_string_literal: true

require_relative "bareruby_ast/node_base"
require_relative "bareruby_ast/sub_code_block_terminal_node"
require_relative "bareruby_ast/root_node"
require_relative "bareruby_ast/program_node"
require_relative "bareruby_ast/statements_node"
require_relative "bareruby_ast/nil_node"
require_relative "bareruby_ast/true_node"
require_relative "bareruby_ast/false_node"
require_relative "bareruby_ast/integer_node"
require_relative "bareruby_ast/float_node"
require_relative "bareruby_ast/string_node"
require_relative "bareruby_ast/symbol_node"
require_relative "bareruby_ast/interpolated_string_node"
require_relative "bareruby_ast/array_node"
require_relative "bareruby_ast/range_node"
require_relative "bareruby_ast/local_variable_read_node"
require_relative "bareruby_ast/instance_variable_read_node"
require_relative "bareruby_ast/class_variable_read_node"
require_relative "bareruby_ast/global_variable_read_node"
require_relative "bareruby_ast/constant_read_node"
require_relative "bareruby_ast/constant_path_node"
require_relative "bareruby_ast/self_node"
require_relative "bareruby_ast/local_variable_target_node"
require_relative "bareruby_ast/instance_variable_target_node"
require_relative "bareruby_ast/class_variable_target_node"
require_relative "bareruby_ast/global_variable_target_node"
require_relative "bareruby_ast/constant_target_node"
require_relative "bareruby_ast/constant_path_target_node"
require_relative "bareruby_ast/call_target_node"
require_relative "bareruby_ast/index_target_node"
require_relative "bareruby_ast/write_node"
require_relative "bareruby_ast/call_write_node"
require_relative "bareruby_ast/or_write_node"
require_relative "bareruby_ast/and_write_node"
require_relative "bareruby_ast/call_node"
require_relative "bareruby_ast/keyword_argument_node"
require_relative "bareruby_ast/block_argument_node"
require_relative "bareruby_ast/super_node"
require_relative "bareruby_ast/forwarding_super_node"
require_relative "bareruby_ast/yield_node"
require_relative "bareruby_ast/primitive_call_node"
require_relative "bareruby_ast/if_node"
require_relative "bareruby_ast/unless_node"
require_relative "bareruby_ast/and_node"
require_relative "bareruby_ast/or_node"
require_relative "bareruby_ast/case_node"
require_relative "bareruby_ast/when_node"
require_relative "bareruby_ast/while_node"
require_relative "bareruby_ast/until_node"
require_relative "bareruby_ast/for_node"
require_relative "bareruby_ast/break_node"
require_relative "bareruby_ast/next_node"
require_relative "bareruby_ast/return_node"
require_relative "bareruby_ast/retry_node"
require_relative "bareruby_ast/begin_node"
require_relative "bareruby_ast/rescue_node"
require_relative "bareruby_ast/rescue_modifier_node"
require_relative "bareruby_ast/def_node"
require_relative "bareruby_ast/class_node"
require_relative "bareruby_ast/module_node"
require_relative "bareruby_ast/singleton_class_node"
require_relative "bareruby_ast/block_node"
require_relative "bareruby_ast/lambda_node"
require_relative "bareruby_ast/native_def_node"
require_relative "bareruby_ast/parameter_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        Span = Data.define(:path, :start_offset, :end_offset, :start_line, :start_column, :end_line, :end_column)

        attr_reader :root

        def initialize
          @root = RootNode.new(span: nil)
        end

        def inspect_text
          lines = []
          inspect_node(@root, 0, lines, {}.compare_by_identity)
          "#{lines.join("\n")}\n"
        end

        private

        def inspect_node(node, depth, lines, scope_numbers)
          scope_numbers[node] = scope_numbers.size if scope_opening?(node)
          lines << "#{"  " * depth}#{inspect_line(node, scope_numbers)}"
          node.sub_code_blocks.each_value { inspect_sub_code_block(it, depth + 1, lines, scope_numbers) }
        end

        def inspect_sub_code_block(terminal_node, depth, lines, scope_numbers)
          return if terminal_node.after.terminal?

          lines << "#{"  " * depth}#{terminal_node.sub_code_block_name}"
          node = terminal_node.after
          until node.terminal?
            inspect_node(node, depth + 1, lines, scope_numbers)
            node = node.after
          end
        end

        def scope_opening?(node)
          node in ProgramNode | ClassNode | ModuleNode | SingletonClassNode | DefNode | BlockNode | LambdaNode
        end

        def inspect_line(node, scope_numbers)
          fields = node.deconstruct_keys(nil).except(:span)
          inspected_fields = fields.filter_map { |name, value| inspect_field(name, value, scope_numbers) }
          [kind_name(node), *inspected_fields, inspect_span(node.span)].compact.join(" ")
        end

        def kind_name(node)
          class_name = node.class.name.split("::").last
          class_name.delete_suffix("Node").gsub(/(?<=.)(?=[A-Z])/, "_").downcase
        end

        def inspect_span(span) = ("@#{span.start_line}" if span)

        def inspect_field(name, value, scope_numbers)
          case value
          in SubCodeBlockTerminalNode | nil then nil
          in NodeBase then "#{name}=#{scope_numbers.fetch(value)}"
          in Symbol then "#{name}=#{value}"
          else "#{name}=#{value.inspect}"
          end
        end
      end
    end
  end
end

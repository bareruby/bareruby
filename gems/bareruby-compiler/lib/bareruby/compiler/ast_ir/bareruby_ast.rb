# frozen_string_literal: true

require_relative "bareruby_ast/node_base"
require_relative "bareruby_ast/sub_code_block_terminal_node"
require_relative "bareruby_ast/root_node"
require_relative "bareruby_ast/program_node"
require_relative "bareruby_ast/scope_node"
require_relative "bareruby_ast/variable_definition_node"
require_relative "bareruby_ast/statements_node"
require_relative "bareruby_ast/nil_node"
require_relative "bareruby_ast/true_node"
require_relative "bareruby_ast/false_node"
require_relative "bareruby_ast/integer_node"
require_relative "bareruby_ast/float_node"
require_relative "bareruby_ast/string_node"
require_relative "bareruby_ast/symbol_node"
require_relative "bareruby_ast/embedded_statements_node"
require_relative "bareruby_ast/interpolated_string_node"
require_relative "bareruby_ast/array_node"
require_relative "bareruby_ast/range_node"
require_relative "bareruby_ast/local_variable_read_node"
require_relative "bareruby_ast/local_variable_target_node"
require_relative "bareruby_ast/constant_read_node"
require_relative "bareruby_ast/constant_target_node"
require_relative "bareruby_ast/instance_variable_read_node"
require_relative "bareruby_ast/instance_variable_target_node"
require_relative "bareruby_ast/class_variable_read_node"
require_relative "bareruby_ast/class_variable_target_node"
require_relative "bareruby_ast/global_variable_read_node"
require_relative "bareruby_ast/global_variable_target_node"
require_relative "bareruby_ast/attribute_target_node"
require_relative "bareruby_ast/index_target_node"
require_relative "bareruby_ast/write_node"
require_relative "bareruby_ast/operator_write_node"
require_relative "bareruby_ast/or_write_node"
require_relative "bareruby_ast/and_write_node"
require_relative "bareruby_ast/nil_argument_path_node"
require_relative "bareruby_ast/call_node"
require_relative "bareruby_ast/argument_node"
require_relative "bareruby_ast/region_argument_node"
require_relative "bareruby_ast/region_holder_node"
require_relative "bareruby_ast/environment_node"
require_relative "bareruby_ast/moved_region_node"
require_relative "bareruby_ast/block_argument_node"
require_relative "bareruby_ast/super_node"
require_relative "bareruby_ast/yield_node"
require_relative "bareruby_ast/new_instance_node"
require_relative "bareruby_ast/proc_call_node"
require_relative "bareruby_ast/raise_exception_node"
require_relative "bareruby_ast/primitive_call_node"
require_relative "bareruby_ast/if_node"
require_relative "bareruby_ast/unless_node"
require_relative "bareruby_ast/and_node"
require_relative "bareruby_ast/or_node"
require_relative "bareruby_ast/case_node"
require_relative "bareruby_ast/when_node"
require_relative "bareruby_ast/case_subject_node"
require_relative "bareruby_ast/while_node"
require_relative "bareruby_ast/until_node"
require_relative "bareruby_ast/for_node"
require_relative "bareruby_ast/break_node"
require_relative "bareruby_ast/next_node"
require_relative "bareruby_ast/return_node"
require_relative "bareruby_ast/retry_node"
require_relative "bareruby_ast/begin_node"
require_relative "bareruby_ast/rescue_node"
require_relative "bareruby_ast/ensure_node"
require_relative "bareruby_ast/exception_region_node"
require_relative "bareruby_ast/failure_node"
require_relative "bareruby_ast/rescue_modifier_node"
require_relative "bareruby_ast/method_definition_node"
require_relative "bareruby_ast/class_node"
require_relative "bareruby_ast/module_node"
require_relative "bareruby_ast/singleton_class_node"
require_relative "bareruby_ast/block_node"
require_relative "bareruby_ast/lambda_node"
require_relative "bareruby_ast/parameter_node"
require_relative "bareruby_ast/dumper"
require_relative "bareruby_ast/loader"
require_relative "bareruby_ast/type_name"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        Span = Data.define(:path, :start_offset, :end_offset, :start_line, :start_column, :end_line, :end_column)

        attr_reader :root

        def self.load(text) = new(Loader.new(text).root)

        def initialize(root = RootNode.new(span: nil))
          @root = root
        end

        # The default inspect would follow the root node to the whole tree. inspect_text and dump write the tree.
        def inspect = "#<BareRubyAST>"

        def inspect_text
          nodes = []
          nodes_in_order(@root, nodes)
          numbers = reference_numbers(nodes)
          lines = []
          inspect_node(@root, 0, lines, numbers)
          "#{lines.join("\n")}\n"
        end

        def dump = Dumper.new(@root).dump

        def to_tree = node_tree(@root)

        private

        def node_tree(node)
          fields = node.deconstruct_keys(nil).except(:span).reject { |_, value| value.is_a?(SubCodeBlockTerminalNode) }
          fields.transform_values! { field_value(it) }
          blocks = node.sub_code_blocks.transform_values { block_tree(it) }
          { id: node.object_id, kind: node.class.kind_name.to_sym, line: node.span&.start_line, fields:, blocks: }
        end

        def field_value(value)
          case value
          when NodeBase then value.object_id
          when Array then value.map { field_value(it) }
          else value
          end
        end

        def block_tree(terminal)
          children = []
          child = terminal.after
          until child.terminal?
            children << node_tree(child)
            child = child.after
          end
          tree = { reachable: terminal.reachable, children: }
          tree[:restores_stack_position] = true if terminal.restores_stack_position
          tree[:keeps_exception_region] = true if terminal.keeps_exception_region
          tree
        end

        def nodes_in_order(node, nodes)
          nodes << node
          node.sub_code_blocks.each_value do |terminal_node|
            child = terminal_node.after
            until child.terminal?
              nodes_in_order(child, nodes)
              child = child.after
            end
          end
          nil
        end

        def reference_numbers(nodes)
          referenced = {}.compare_by_identity
          nodes.each do |node|
            references = node.deconstruct_keys(nil).values.flatten.grep(NodeBase).reject(&:terminal?)
            references.each { referenced[it] = true }
          end
          numbers = {}.compare_by_identity
          nodes.each { numbers[it] = numbers.size + 1 if referenced.key?(it) }
          numbers
        end

        def inspect_node(node, depth, lines, numbers)
          lines << "#{"  " * depth}#{inspect_line(node, numbers)}"
          node.sub_code_blocks.each_value { inspect_sub_code_block(it, depth + 1, lines, numbers) }
        end

        def inspect_sub_code_block(terminal_node, depth, lines, numbers)
          name = terminal_node.sub_code_block_name
          node = terminal_node.after
          begin_else = name == :else_clause && terminal_node.parent.is_a?(BeginNode)
          return if node.terminal? && !begin_else

          reachable = (" reachable=#{terminal_node.reachable}" unless terminal_node.reachable.nil?)
          lines << "#{"  " * depth}#{name}#{reachable}"
          until node.terminal?
            inspect_node(node, depth + 1, lines, numbers)
            node = node.after
          end
        end

        def inspect_line(node, numbers)
          number = ("##{numbers[node]}" if numbers.key?(node))
          fields = node.deconstruct_keys(nil).except(:span)
          inspected_fields = fields.filter_map { |name, value| inspect_field(name, value, numbers) }
          [node.class.kind_name, number, *inspected_fields, inspect_span(node.span)].compact.join(" ")
        end

        def inspect_span(span) = ("@#{span.start_line}" if span)

        def inspect_field(name, value, numbers)
          case value
          in SubCodeBlockTerminalNode | nil then nil
          in NodeBase then "#{name}=##{numbers.fetch(value)}"
          in [NodeBase, *] then "#{name}=[#{value.map { "##{numbers.fetch(it)}" }.join(", ")}]"
          in Symbol then "#{name}=#{value}"
          else "#{name}=#{value.inspect}"
          end
        end
      end
    end
  end
end

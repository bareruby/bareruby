# frozen_string_literal: true

require "psych"
require_relative "node_base"
require_relative "begin_node"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class Dumper
          def initialize(root)
            @root = root
            @ids = {}.compare_by_identity
            number_referenced_nodes
          end

          def dump
            builder = Psych::Visitors::YAMLTree.create
            builder << entry(@root)
            nodes = builder.tree.grep(Psych::Nodes::Mapping).select { it.children.first.value == "node" }
            nodes.each { it.children.fetch(1).style = Psych::Nodes::Mapping::FLOW }
            builder.tree.yaml(nil, line_width: -1)
          end

          private

          def number_referenced_nodes
            nodes = [@root, *@root.each_descendant]
            referenced_nodes = nodes & nodes.flat_map(&:references)
            referenced_nodes.each.with_index(1) { |node, id| @ids[node] = id }
            nil
          end

          def entry(node)
            entry = { "node" => header(node) }
            node.sub_code_blocks.each do |name, terminal_node|
              entries = sub_code_block_entries(terminal_node)
              begin_else = name == :else_clause && node.is_a?(BeginNode)
              entry[name.name] = entries if begin_else || !entries.empty?
            end
            entry
          end

          def sub_code_block_entries(terminal_node)
            entries = terminal_node.map { entry(it) }
            terminal_header = header(terminal_node)
            entries.unshift({ "node" => terminal_header }) if terminal_header.key?("fields")
            entries
          end

          def header(node)
            line = node.span&.start_line
            { "kind" => node.class.kind_name, "id" => @ids[node], "line" => line, "fields" => fields(node) }.compact
          end

          def fields(node)
            values = node.deconstruct_keys(nil).slice(*node.class.field_names).compact
            values.reject! { |name, value| value == node.class.defaults[name] } if node.terminal?
            values.to_h { |name, value| [name.name, field_value(value)] } unless values.empty?
          end

          def field_value(value)
            case value
            when NodeBase then { "ref" => @ids.fetch(value) }
            when Array then value.map { field_value(it) }
            when Symbol then value.name
            when String then { "string" => text(value) }
            else value
            end
          end

          # The value of a string literal is binary, and Psych would write its characters outside ASCII in Base64.
          def text(string)
            text = string.dup.force_encoding(Encoding::UTF_8)
            text.valid_encoding? ? text : text.b
          end
        end
      end
    end
  end
end

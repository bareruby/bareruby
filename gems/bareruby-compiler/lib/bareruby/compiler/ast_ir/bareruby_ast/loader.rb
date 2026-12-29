# frozen_string_literal: true

require "yaml"
require_relative "begin_node"
require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class Loader
          def initialize(text)
            @text = text
            @stand_ins = Hash.new { |stand_ins, id| stand_ins[id] = Object.new }
            @referenced_nodes = {}
            @nodes = []
            classes = BareRubyAST.constants.map { BareRubyAST.const_get(it) }
            node_classes = classes.select { it.is_a?(Class) && it < NodeBase }
            @node_classes = node_classes.to_h { [it.kind_name, it] }
          end

          # A reference may come before the node that it points to, so it holds a stand-in until every node is made.
          def root
            root = make_node(YAML.safe_load(@text, symbolize_names: true))
            @nodes.each { it.redirect_references(@referenced_nodes) }
            root
          end

          private

          def make_node(entry)
            header = entry.fetch(:node)
            node = instantiate(entry)
            @nodes << node
            @referenced_nodes[@stand_ins[header[:id]]] = node if header.key?(:id)
            entry.except(:node).each { |name, entries| fill(node.sub_code_blocks.fetch(name), entries) }
            node
          end

          def fill(terminal_node, entries)
            entries.each do |entry|
              header = entry.fetch(:node)
              if header.fetch(:kind) == SubCodeBlockTerminalNode.kind_name
                write_fields(terminal_node, field_values(header))
              else
                terminal_node.insert_before(make_node(entry))
              end
            end
          end

          def instantiate(entry)
            header = entry.fetch(:node)
            node_class = @node_classes.fetch(header.fetch(:kind))
            fields = field_values(header)
            keywords = node_class.keyword_names.to_h { [it, fields[it]] }
            keywords[:else_present] = entry.key?(:else_clause) if node_class == BeginNode
            node = node_class.new(span: span(header[:line]), **keywords)
            write_fields(node, fields.except(*node_class.keyword_names))
            node
          end

          def span(line) = (Span.new(**Span.members.to_h { [it, nil] }, start_line: line) if line)

          def write_fields(node, fields) = fields.each { |name, value| node.public_send(:"#{name}=", value) }

          def field_values(header) = header.fetch(:fields, {}).transform_values { field_value(it) }

          def field_value(value)
            case value
            in String then value.to_sym
            in Array then value.map { field_value(it) }
            in { string: } then string
            in { ref: } then @stand_ins[ref]
            else value
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"
require_relative "sub_code_block_terminal_node"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class ClassDefinitionNode < NodeBase
          attr_reader :name, :kind, :includes, :method_definitions

          # The sub code blocks stay one literal per line as in the other node classes.
          # rubocop:disable-next Metrics/MethodLength
          def initialize(span:, name:, kind:)
            super(span:)
            @name = name
            @kind = kind
            @includes = []
            @method_definitions = []
            @sub_code_blocks = {
              instance_variable_definitions: SubCodeBlockTerminalNode.new(self, :instance_variable_definitions),
              class_variable_definitions: SubCodeBlockTerminalNode.new(self, :class_variable_definitions),
              constant_definitions: SubCodeBlockTerminalNode.new(self, :constant_definitions),
              singleton_class_definition: SubCodeBlockTerminalNode.new(self, :singleton_class_definition)
            }
          end

          def instance_variable_definitions = @sub_code_blocks[:instance_variable_definitions]
          def class_variable_definitions = @sub_code_blocks[:class_variable_definitions]
          def constant_definitions = @sub_code_blocks[:constant_definitions]
          def singleton_class_definition = @sub_code_blocks[:singleton_class_definition]

          def deconstruct_keys(_keys)
            {
              span:, name:, kind:, includes:, method_definitions:, instance_variable_definitions:,
              class_variable_definitions:, constant_definitions:, singleton_class_definition:
            }
          end
        end
      end
    end
  end
end

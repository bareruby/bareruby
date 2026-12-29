# frozen_string_literal: true

require_relative "../pass"
require_relative "ast_ir/create_cpp_source/cpp_types"

module BareRuby
  module Compiler
    module Pass
      # Finds the struct that has the data member for each instance variable. A variable belongs to its self, but the
      # struct of a class that the native functions take has the variables that the methods of the class use.
      class InstanceVariableOwners
        include ASTIR::CreateCppSource::CppTypes

        INSTANCE_VARIABLES = [AST::InstanceVariableReadNode, AST::InstanceVariableTargetNode].freeze

        def initialize(root, native_headers)
          @root = root
          @native_headers = native_headers
        end

        # The nodes of the variables under the type of the struct, in the order of the tree.
        def groups
          nodes = stored_variables
          places = nodes.select { in_method?(it) }.to_h { [[lexical_class(it), it.name], true] }
          nodes.group_by { member_owner(it.enclosing_self_variable.type, it.name, places) }
        end

        private

        # A variable whose type holds no C++ value has no data member.
        def stored_variables
          nodes = @root.programs.each_descendant.select { INSTANCE_VARIABLES.include?(it.class) }
          nodes.reject { valueless?(it.type) }
        end

        # The statements of the top level run on one object only, so the subclasses do not have their variables.
        def in_method?(node)
          node.enclosing_self_variable.parent.parent.is_a?(AST::MethodDefinitionNode)
        end

        def lexical_class(node)
          definition = node.each_ancestor.find(&:class_definition?)
          definition ? AST::TypeName.class_of_singleton(definition.body_scope.self_variable.type) : :Object
        end

        # A function that takes an instance of an ancestor reads the variables that the methods of the ancestor use.
        def member_owner(type, name, places)
          @native_headers.exposed_ancestors(type).find do |ancestor|
            @native_headers.ancestors(ancestor).any? { places.key?([it, name]) }
          end || type
        end
      end
    end
  end
end

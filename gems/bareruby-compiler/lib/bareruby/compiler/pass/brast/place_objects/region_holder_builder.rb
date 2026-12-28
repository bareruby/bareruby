# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"
require_relative "object_references"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Makes the node that tells the passes after this one where an object of an earlier run can be.
          class RegionHolderBuilder
            def initialize(references)
              @references = references
            end

            def build(span, base, path)
              read, rest = base_read(span, base, path)
              holder = Compiler::ASTIR::BareRubyAST::RegionHolderNode.new(span:, path: rest)
              holder.base.insert_before(read)
              holder
            end

            private

            # The node that reads the base, and the path from the value of that node.
            def base_read(span, base, path)
              return [local_read(span, base), path] if base.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)

              name, *rest = path
              case name
              when /\A\$/ then [global_read(span, name), rest]
              when /\A@@/ then [class_variable_read(span, base, name), rest]
              when /\A@/ then [class_read(span, base), path]
              else [constant_read(span, base, name), rest]
              end
            end

            def local_read(span, variable)
              read = Compiler::ASTIR::BareRubyAST::LocalVariableReadNode.new(span:, variable:)
              read.type = variable.type
              read
            end

            def global_read(span, name)
              read = Compiler::ASTIR::BareRubyAST::GlobalVariableReadNode.new(span:, name:)
              read.type = @references.variable_node(ObjectReferences::GLOBALS, name).type
              read
            end

            def class_variable_read(span, class_object, name)
              node = @references.variable_node(class_object, name)
              read = Compiler::ASTIR::BareRubyAST::ClassVariableReadNode.new(span:, name:)
              read.type = node.type
              read.owners = node.owners
              read
            end

            def class_read(span, class_object)
              constant = @references.class_constant(class_object)
              owned_read(span, constant, constant.owners)
            end

            # A target that only writes has no owners, so the owner comes from the class that keeps the constant.
            def constant_read(span, class_object, name)
              owner = class_object[/\A#<Class:(.+)>\z/, 1].to_sym
              owned_read(span, @references.variable_node(class_object, name), [owner])
            end

            def owned_read(span, node, owners)
              read = Compiler::ASTIR::BareRubyAST::ConstantReadNode.new(span:, name: node.name, qualified: false)
              read.type = node.type
              read.owners = owners
              read
            end
          end
        end
      end
    end
  end
end

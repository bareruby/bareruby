# frozen_string_literal: true

require_relative "../../../pass"
require_relative "../../ast_ir/create_cpp_source/native_headers"
require_relative "../../instance_variable_owners"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class TraceReachableCode
          # Stops the compilation when the instances of the subclasses give one data member of a struct several types.
          class MemberTypeCheck
            def initialize(root)
              native_headers = ASTIR::CreateCppSource::NativeHeaders.new(root)
              @instance_variable_owners = InstanceVariableOwners.new(root, native_headers)
            end

            def check
              @instance_variable_owners.groups.each_value { check_types(it) }
              nil
            end

            private

            # One struct has one type for each data member, whatever subclass the instance is of. A read has the type of
            # the value at that point, so the assignments alone tell the type of the data member.
            def check_types(nodes)
              nodes.grep(AST::InstanceVariableTargetNode).group_by(&:name).each do |name, same|
                types = same.map(&:type).uniq
                next if types.one?

                span = same.find { it.type != types.first }.span
                raise Compiler::Error, "#{span.path}:#{span.start_line}: #{name} has the types #{types.join(", ")}"
              end
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "node_base"

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class SubCodeBlockTerminalNode < NodeBase
          include Enumerable

          attr_accessor :reachable, :restores_stack_position, :keeps_exception_region

          def initialize(parent, sub_code_block_name)
            super(span: nil)
            @parent = parent
            @sub_code_block_name = sub_code_block_name
            @before = self
            @after = self
            @reachable = nil
            @restores_stack_position = false
            @keeps_exception_region = false
          end

          def terminal? = true

          # The next node is read first because the block may detach or replace the node that it takes.
          def each(&)
            return to_enum(:each) unless block_given?

            node = after
            until node.terminal?
              following = node.after
              yield node
              node = following
            end
            self
          end

          def each_descendant(&)
            return to_enum(:each_descendant) unless block_given?

            each do |node|
              yield node
              node.each_descendant(&)
            end
          end

          def empty? = after.terminal?
          def last = (before unless empty?)

          private

          def initialize_copy(source)
            super
            @sub_code_block_name = source.sub_code_block_name
            @before = self
            @after = self
          end
        end
      end
    end
  end
end

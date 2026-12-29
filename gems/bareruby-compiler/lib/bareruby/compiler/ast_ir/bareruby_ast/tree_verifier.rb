# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        class TreeVerifier
          class Error < StandardError; end

          def initialize(root)
            @root = root
          end

          def verify
            verify_chains(@root)
            nil
          end

          private

          def verify_chains(owner)
            owner.sub_code_blocks.each do |name, terminal_node|
              [terminal_node, *terminal_node.each].each { verify_place(owner, name, it) }
              terminal_node.each { verify_chains(it) }
            end
          end

          def verify_place(owner, name, node)
            raise Error, "a node in #{name} points to another parent" unless node.parent.equal?(owner)
            raise Error, "a node in #{name} has another name" unless node.sub_code_block_name == name
          end
        end
      end
    end
  end
end

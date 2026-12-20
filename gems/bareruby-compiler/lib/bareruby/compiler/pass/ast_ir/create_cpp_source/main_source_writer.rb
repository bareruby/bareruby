# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          class MainSourceWriter
            def initialize(root)
              @root = root
              @names = {}.compare_by_identity
            end

            def source
              lines = ["#include <cstdint>", "#include \"nilable.hpp\"", "", "int main() {"]
              chain(@root.programs).each { lines.concat(program_lines(it)) }
              lines << "}"
              "#{lines.join("\n")}\n"
            end

            private

            def chain(terminal)
              nodes = []
              node = terminal.after
              until node.terminal?
                nodes << node
                node = node.after
              end
              nodes
            end

            def program_lines(_program)
              ["  {", "  }"]
            end
          end
        end
      end
    end
  end
end

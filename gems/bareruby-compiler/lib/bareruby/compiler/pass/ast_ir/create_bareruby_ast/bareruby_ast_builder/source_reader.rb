# frozen_string_literal: true

require "prism"
require_relative "parse_tree"

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateBareRubyAST
          class BareRubyASTBuilder
            # Reads each required file once, as CRuby does, so it lasts while one tree is built.
            class SourceReader
              def initialize(libraries)
                @libraries = libraries
                @read_paths = []
              end

              # Does not count as requiring the file, as CRuby runs the entry point again when a file requires it.
              def program(path)
                parse_result = Prism.parse_file(path)
                if parse_result.failure?
                  # The first element is not always the first in the source. A missing end follows the error at the end
                  # of the file.
                  error = parse_result.errors.min_by { it.location.start_offset }
                  raise Compiler::Error, "#{path}:#{error.location.start_line}: #{error.message}"
                end

                ParseTree.new(self, path, parse_result.value).program_node
              end

              def library_paths(name) = @libraries[name]

              def required_programs(paths) = paths.filter_map { program(it) if first_read?(it) }

              private

              def first_read?(path)
                real_path = File.realpath(path)
                return false if @read_paths.include?(real_path)

                @read_paths << real_path
                true
              end
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

require_relative "compiler/version"
require_relative "compiler/ast_ir/bareruby_ast"
require_relative "compiler/pass"
require_relative "compiler/pipeline"
require_relative "compiler/compilation"

module BareRuby
  module Compiler
    class Error < StandardError; end
    # Your code goes here...
  end
end

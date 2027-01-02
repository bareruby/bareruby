# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      class Bang < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def bang = Primitive.raise_exception(Bang)
    RUBY
    let(:first_line) { core_text.lines.size + 1 }
    let(:methods) { nodes_of_kind(tree, :method_definition).select { first_line <= it.fetch(:line) } }
    let(:variables) { nodes_of_kind(tree, :variable_definition).to_h { [it.fetch(:id), it[:fields].fetch(:type)] } }
    let(:types) { methods.map { variables.fetch(it[:fields].fetch(:return_variable)) } }

    context "with a block that always raises" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        fixed { boom }
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a block that returns a value" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        fixed { 4 }
      RUBY

      it { expect(types).to match(%i[Float]) }
    end

    context "with a block that raises and a block that returns a value" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        fixed { boom }
        fixed { 4 }
      RUBY

      it { expect(types).to match(%i[never Float]) }
    end

    context "with an argument in place of the default value" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        fixed(4) { boom }
      RUBY

      it { expect(types).to match(%i[Float]) }
    end

    context "with a return in the body after a block that always raises" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield)
          return 1.5
        end
        fixed { boom }
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a default value that raises after one that yields" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield, b = boom)
          return 1.5
        end
        fixed { 4 }
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a path that does not yield in a block that calls the method around it" do
      let(:program_text) { <<~RUBY }
        def fixed(n, a = (n < 1 ? 0.5 : yield)) = 1.5
        def around(n) = fixed(n) { around(n - 1) }
        around(3)
      RUBY

      it { expect(types).to match(%i[Float Float]) }
    end

    context "with a block that calls the method around it on every path" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        def endless(n) = fixed { endless(n - 1) }
        endless(3)
      RUBY

      it { expect(types).to match([nil, nil]) }
    end
  end
end

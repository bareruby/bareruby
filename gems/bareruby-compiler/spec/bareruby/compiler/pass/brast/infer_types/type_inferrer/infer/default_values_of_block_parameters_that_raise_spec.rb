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
    let(:yields) { nodes_of_kind(tree, :yield).map { it[:fields].fetch(:type) } }
    let(:variables) { nodes_of_kind(tree, :variable_definition).to_h { [it.fetch(:id), it[:fields].fetch(:type)] } }
    let(:returns) { nodes_of_kind(tree, :block).map { variables.fetch(it[:fields].fetch(:return_variable)) } }

    context "with a yield without a value and a yield with a value" do
      let(:program_text) { <<~RUBY }
        def run
          yield
          yield(4)
        end
        run { |a = boom| 1.5 }
      RUBY

      it { expect(yields).to match(%i[never Float]) }
      it { expect(returns).to match(%i[Float]) }
    end

    context "with a yield without a value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        run { |a = boom| 1.5 }
      RUBY

      it { expect(yields).to match(%i[never]) }
      it { expect(returns).to match(%i[never]) }
    end

    context "with a body that reads the parameter" do
      let(:program_text) { <<~RUBY }
        def run
          yield
          yield(4)
        end
        run { |a = boom| a }
      RUBY

      it { expect(yields).to match(%i[never Int32]) }
      it { expect(returns).to match(%i[Int32]) }
    end

    context "with a yield without the keyword and a yield with the keyword" do
      let(:program_text) { <<~RUBY }
        def run
          yield
          yield(k: 4)
        end
        run { |k: boom| 1.5 }
      RUBY

      it { expect(yields).to match(%i[never Float]) }
      it { expect(returns).to match(%i[Float]) }
    end

    context "with a default value that raises on one path" do
      let(:program_text) { <<~RUBY }
        def run(n) = yield(n)
        run(3) { |n, a = (n < 1 ? boom : 4)| 1.5 }
      RUBY

      it { expect(yields).to match(%i[Float]) }
      it { expect(returns).to match(%i[Float]) }
    end

    context "with a default value that always raises after one that completes" do
      let(:program_text) { <<~RUBY }
        def run = yield
        run { |a = 4, b = boom| 1.5 }
      RUBY

      it { expect(yields).to match(%i[never]) }
      it { expect(returns).to match(%i[never]) }
    end

    context "with a yield to a block that always raises in the default value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed = run { |a = yield| 1.5 }
        fixed { boom }
      RUBY

      it { expect(yields).to match(%i[never never]) }
      it { expect(returns).to match(%i[never never]) }
    end

    context "with a yield to a block that returns a value in the default value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed = run { |a = yield| 1.5 }
        fixed { 4 }
      RUBY

      it { expect(yields).to match(%i[Float Int32]) }
      it { expect(returns).to match(%i[Float Int32]) }
    end

    context "with a block that calls the method around it in the default value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed = run { |a = yield| 1.5 }
        def around(n) = fixed { n < 0 ? boom : around(n - 1) }
        around(3)
      RUBY

      it { expect(yields).to match(%i[never never]) }
      it { expect(returns).to match(%i[never never]) }
    end
  end
end

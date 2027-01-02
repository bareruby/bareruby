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
      end
      class Object < BasicObject
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      end
      class String
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
    RUBY
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:types) { children(scope, :variables).drop(1).map { it[:fields].fetch(:type) } }

    context "with lambdas of different numbers of parameters" do
      let(:program_text) { <<~RUBY }
        def pick(c) = c ? ->(x) { x } : ->(x, y = 1.5) { x }
        f = pick(true)
        a = f.call(3)
      RUBY

      it { expect(types).to match([:"Proc[(Int32) -> Int32 | (Int32, Float) -> Int32]", :Int32]) }
    end

    context "with lambdas of different keywords" do
      let(:program_text) { <<~RUBY }
        def pick(c) = c ? ->(x, k: 1) { x } : ->(x, j: 1.5) { x }
        f = pick(true)
        a = f.call(3)
      RUBY

      it { expect(types).to match([:"Proc[(Int32, j: Float) -> Int32 | (Int32, k: Int32) -> Int32]", :Int32]) }
    end

    context "with two variables that take the same lambdas in different orders" do
      let(:program_text) { <<~RUBY }
        short = -> { 1 }
        long = ->(x) { 1 }
        f = short
        f = long
        g = long
        g = short
      RUBY
      let(:proc_type) { :"Proc[() -> Int32 | (never) -> Int32]" }

      it { expect(types.last(2)).to match([proc_type, proc_type]) }
    end

    context "with several lambdas of each number of parameters" do
      let(:program_text) { <<~RUBY }
        f = ->(x) { nil }
        f = ->(x, y) { 1 }
        f = ->(x) { 1 }
        f = ->(x, y) { 2 }
      RUBY

      it { expect(types).to match([:"Proc[(never) -> Int32? | (never, never) -> Int32]"]) }
    end

    context "with lambdas that take and return values of types without a common type" do
      let(:program_text) { <<~RUBY }
        def pick(c) = c ? ->(x) { x } : ->(x, y) { y }
        f = pick(true)
        a = f.call(3)
        b = f.call("s", "t")
      RUBY
      let(:proc_type) { :"Proc[(Int32) -> Int32 | (String, String) -> String]" }

      it { expect(types).to match([proc_type, :Int32, :String]) }
    end

    context "with a Proc that returns Procs of different numbers of parameters or nil" do
      let(:program_text) { <<~RUBY }
        f = nil
        f = -> { 1 }
        f = ->(x) { 1 }
        g = proc { f }
      RUBY
      let(:proc_type) { :"Proc[() -> Int32 | (never) -> Int32]?" }

      it { expect(types).to match([proc_type, :"Proc[() -> #{proc_type}]"]) }
    end

    context "with a method that yields to blocks of different numbers of parameters" do
      let(:program_text) { <<~RUBY }
        def give = yield(1)
        f = proc { |x| 1 }
        f = proc { |x, y| y } if true
        a = give(&f)
        b = give { |x| 2 }
        c = give { |x, y| 3 }
      RUBY
      let(:yields) { nodes_of_kind(tree, :yield).map { it[:fields] } }

      it { expect(yields.map { it.fetch(:callees).size }).to contain_exactly(2, 1, 1) }
      it { expect(types.last(3)).to match(%i[Int32? Int32 Int32]) }
    end
  end
end

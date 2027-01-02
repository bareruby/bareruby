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

    context "with a method that raises on every path but the one that calls itself" do
      let(:program_text) { <<~RUBY }
        def countdown(n) = n < 1 ? boom : countdown(n - 1)
        countdown(2)
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a method that also returns a value" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          return 4 if n < 2
          n < 3 ? boom : countdown(n - 1)
        end
        countdown(5)
      RUBY

      it { expect(types).to match(%i[Int32]) }
    end

    context "with methods that call one another" do
      let(:program_text) { <<~RUBY }
        def first(n) = second(n)
        def second(n) = third(n)
        def third(n) = n < 1 ? boom : first(n - 1)
        first(4)
      RUBY

      it { expect(types).to match(%i[never never never]) }
    end

    context "with a call of itself that may be skipped before the exception" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          countdown(n - 1) if 5 < n
          boom if n < 1
          countdown(n - 1)
        end
        countdown(7)
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a call of itself in a loop that may not run before the exception" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          while 5 < n
            countdown(n - 1)
          end
          boom if n < 1
          countdown(n - 1)
        end
        countdown(2)
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a retry on the only path that does not call itself" do
      let(:program_text) { <<~RUBY }
        def again(n)
          begin
            boom if n < 1
          rescue Boom
            retry
          end
          again(n - 1)
        end
        again(0)
      RUBY

      it { expect(types).to match(%i[never]) }
    end

    context "with a call of itself before the exception" do
      let(:program_text) { <<~RUBY }
        def endless(n)
          endless(n - 1)
          boom if n < 1
          endless(n)
        end
        endless(3)
      RUBY

      it { expect(types).to match([nil]) }
    end

    context "with a call of itself before a loop that raises" do
      let(:program_text) { <<~RUBY }
        def endless(n)
          endless(n - 1)
          while n < 1
            boom
          end
          endless(n)
        end
        endless(3)
      RUBY

      it { expect(types).to match([nil]) }
    end
  end
end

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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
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
      def give = yield
    RUBY
    let(:variables) { nodes_of_kind(tree, :variable_definition).to_h { [it.fetch(:id), it[:fields].fetch(:type)] } }
    let(:methods) { nodes_of_kind(tree, :method_definition).map { it.fetch(:fields) } }
    let(:callers) { methods.select { %i[failing fixed].include?(it.fetch(:name)) } }
    let(:types) { callers.map { variables.fetch(it.fetch(:return_variable)) } }

    context "with a method that yields" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32]) }
    end

    context "with a method that yields from the block it passes on" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32]) }
    end

    context "with a method that passes on its block parameter" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def run(&block) = pass(&block)
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32]) }
    end

    context "with a method that calls itself with a block that yields" do
      let(:program_text) { <<~RUBY }
        def pick(n) = n < 1 ? yield : pick(n - 1) { yield }
        def run = pick(2) { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32]) }
    end

    context "with a method that calls a Proc in a global variable" do
      let(:program_text) { <<~RUBY }
        def run
          $kept = proc { yield } unless $kept
          $kept.call
        end
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32?]) }
    end

    context "with a method that assigns its block parameter" do
      let(:program_text) { <<~RUBY }
        def pass(&block)
          $kept = block unless $kept
          block = $kept
          block.call
        end
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          nil
        end
        def fixed
          run { 4 }
        rescue Boom
          nil
        end
        failing(1)
        fixed
      RUBY

      it { expect(types).to eq(%i[Int32? Int32?]) }
    end
  end
end

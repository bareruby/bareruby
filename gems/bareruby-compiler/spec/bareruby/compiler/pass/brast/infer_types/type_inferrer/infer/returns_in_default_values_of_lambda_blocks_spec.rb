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

    let(:targets) { nodes_of_kind(tree, :return).map { it.fetch(:fields).fetch(:target) } }
    let(:block_ids) { nodes_of_kind(tree, :block).map { it.fetch(:id) } }

    let(:core_text) { <<~RUBY }
      class BasicObject
      end
      class Object < BasicObject
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
    RUBY

    context "with returns in the default values of a positional and a keyword parameter" do
      let(:program_text) { <<~RUBY }
        def run(c)
          lambda { |a = (return 5 if c; 3), b: (return 6 if c; 4)| a }.call
          7
        end
        run(true)
      RUBY

      it { expect(targets).to eq([block_ids.first, block_ids.first]) }
    end

    context "with a return in the default value of a parameter that no call leaves out" do
      let(:program_text) { <<~RUBY }
        def run(c)
          lambda { |a = (return 5 if c; 3)| a }.call(1)
          7
        end
        run(true)
      RUBY

      it { expect(targets).to eq(block_ids) }
    end

    context "with a lambda in the default value of a lambda" do
      let(:program_text) { <<~RUBY }
        def run(c)
          lambda { |a = lambda { |b = (return 5 if c; 3)| b }.call| a }.call
          7
        end
        run(true)
      RUBY

      it { expect(targets).to eq([block_ids.last]) }
    end

    context "with a proc in the default value of a lambda" do
      let(:program_text) { <<~RUBY }
        def run(c)
          lambda { |a = proc { |b = (return 5 if c; 3)| b }.call| a }.call
          7
        end
        run(true)
      RUBY

      it { expect(targets).to eq([block_ids.first]) }
    end

    context "with a lambda in two copies of a method" do
      let(:program_text) { <<~RUBY }
        def run(c)
          lambda { |a = (return 5 if c; 3)| a }.call
          7
        end
        run(true)
        run(nil)
      RUBY

      it { expect(targets).to eq(block_ids) }
    end

    context "with a super that calls lambda" do
      let(:program_text) { <<~RUBY }
        class Tool
          def lambda(c)
            super() { |a = (return 5 if c; 3)| a }.call
            7
          end
        end
        Tool.new.lambda(true)
      RUBY

      it { expect(targets).to eq(block_ids) }
    end

    context "with a method named lambda that the program defines" do
      let(:program_text) { <<~RUBY }
        class Tool
          def lambda = yield
          def run(c)
            lambda { |a = (return 5 if c; 3)| a }
            7
          end
        end
        Tool.new.run(true)
      RUBY

      let(:method_definitions) { nodes_of_kind(tree, :method_definition) }
      let(:run_method) { method_definitions.find { it.fetch(:fields).fetch(:name) == :run } }

      it { expect(targets).to eq([run_method.fetch(:id)]) }
    end
  end
end

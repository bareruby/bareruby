# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }
  before { described_class.new(root, definitions).infer }

  let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
  let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
  let(:root) { bareruby_ast.root }
  let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

  describe "#infer" do
    subject(:dump) { bareruby_ast.dump }

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/definitions" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with an assignment in the body of a class" do
      let(:fixture) { "assignment_in_body_of_class" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }

    context "with assignments of class, module and singleton class definitions" do
      let(:source) { <<~RUBY }
        class A
        end
        a = class A
          true
          1
        end
        b = module B
          2.5
        end
        c = class << A
          true
        end
        d = class A
        end
      RUBY

      let(:values) { statements.drop(1).map { children(it, :value).fetch(0) } }
      let(:types) { [%i[class Int32], %i[module Float], %i[singleton_class Bool], %i[class nil]] }

      it { expect(values.map { [it[:kind], it[:fields][:type]] }).to eq(types) }
    end

    context "with assignments of definitions whose bodies end with an include or an extend" do
      let(:source) { <<~RUBY }
        module M
        end
        module N
        end
        a = class A
          3
          include M
        end
        b = class A
          3
          extend M
        end
        c = class A
          3
          include M, N
        end
        d = module B
          3
          include M
        end
        e = module B
          3
          extend M
        end
        f = class << A
          3
          include M
        end
        g = class << A
          3
          extend M
        end
      RUBY

      let(:values) { statements.drop(2).map { children(it, :value).fetch(0) } }

      it { expect(values.map { it[:fields][:type] }).to eq(%i[nil nil nil nil nil nil nil]) }
      it { expect(variable_definitions.drop(1).map { it[:fields][:type] }).to eq(%i[nil nil nil nil nil nil nil]) }
    end

    context "with assignments of definitions with an include or an extend before the last statement" do
      let(:source) { <<~RUBY }
        module M
        end
        a = class A
          include M
          3
        end
        b = module B
          extend M
          2.5
        end
      RUBY

      let(:values) { statements.drop(1).map { children(it, :value).fetch(0) } }

      it { expect(values.map { it[:fields][:type] }).to eq(%i[Int32 Float]) }
    end
  end
end

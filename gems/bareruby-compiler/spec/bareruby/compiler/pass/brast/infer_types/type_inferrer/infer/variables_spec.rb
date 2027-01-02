# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  describe "#infer" do
    subject(:dump) { bareruby_ast.dump }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/variables" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with instance variables of classes, of a singleton class body and of the top level" do
      let(:fixture) { "instance_variables_of_classes_singleton_class_body_and_top_level" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with global variables that the top level and a method assign and read" do
      let(:fixture) { "global_variables_that_top_level_and_method_use" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class variable of a class that a child class assigns and reads" do
      let(:fixture) { "class_variable_that_child_class_uses" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with class variables that no class around them assigns, of a nested class and of the top level" do
      let(:fixture) { "class_variables_that_no_class_around_them_assigns" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with or-assignments and and-assignments to class variables of a class and of its child class" do
      let(:fixture) { "logical_assignments_to_class_variables_of_class_and_child_class" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/assignments" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with an operator assignment to a local variable whose operator returns a 64-bit integer" do
      let(:fixture) { "operator_assignment_whose_operator_returns_64_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an attribute assignment whose setter returns a value of another type" do
      let(:fixture) { "attribute_assignment_whose_setter_returns_another_type" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an index assignment" do
      let(:fixture) { "index_assignment" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to an attribute and to an index of a receiver that may be nil" do
      let(:fixture) { "assignments_to_attribute_and_index_of_receiver_that_may_be_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to an attribute and to an index of native methods with arguments that may be nil" do
      let(:fixture) { "assignments_to_attribute_and_index_of_native_methods_with_nilable_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments whose current values and arguments may be nil" do
      let(:fixture) { "operator_assignments_whose_current_values_and_arguments_may_be_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an operator assignment to an attribute" do
      let(:fixture) { "operator_assignment_to_attribute" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an operator assignment to an index" do
      let(:fixture) { "operator_assignment_to_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments to an attribute and to an index" do
      let(:fixture) { "logical_assignments_to_attribute_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a logical assignment to an index of a receiver that may be nil" do
      let(:fixture) { "logical_assignment_to_index_of_receiver_that_may_be_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments to an attribute and to an index whose values are used" do
      let(:fixture) { "logical_assignments_to_attribute_and_index_whose_values_are_used" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with safe navigation assignments to an attribute of a receiver that may be nil and of nil" do
      let(:fixture) { "safe_navigation_assignments_to_attribute" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments of statements that end with empty parentheses and an empty begin" do
      let(:fixture) { "assignments_of_statements_that_end_with_empty_expression" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

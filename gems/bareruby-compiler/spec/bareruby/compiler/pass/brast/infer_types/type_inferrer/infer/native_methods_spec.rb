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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/native_methods" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with native method definitions whose types are Int, Byte, Int? and Byte?" do
      let(:fixture) { "native_methods_whose_types_are_int_and_byte" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method whose argument matches the type of one row exactly" do
      let(:fixture) { "call_whose_argument_matches_one_row_exactly" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method whose argument two rows accept by widening" do
      let(:fixture) { "call_whose_argument_two_rows_accept_by_widening" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method whose argument of a child class two rows of its ancestors accept" do
      let(:fixture) { "call_whose_argument_of_child_class_two_rows_of_ancestors_accept" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method whose rows differ in the type of self" do
      let(:fixture) { "call_whose_rows_differ_in_type_of_self" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method that two rows accept with neither better than the other" do
      let(:fixture) { "call_that_two_rows_accept_with_neither_better" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method that no row accepts" do
      let(:fixture) { "call_that_no_row_accepts" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of native methods with an argument that may be nil, one with a row for nil and one without" do
      let(:fixture) { "calls_with_argument_that_may_be_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a native method with two arguments that may be nil and a row for nil in the first" do
      let(:fixture) { "call_with_two_arguments_that_may_be_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a native_def and a builtin_def that pass arguments they do not take" do
      let(:fixture) { "calls_with_arguments_that_native_def_and_builtin_def_do_not_take" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with the pointer size of the target" do
      let(:fixture) { "pointer_size" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with native rows that declare the exceptions they raise, one of them chosen for a nil argument" do
      let(:fixture) { "native_rows_that_declare_exceptions" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a native row that a call and a super choose for a value but not for a nil argument" do
      let(:fixture) { "native_row_that_call_and_super_choose_for_value_but_not_for_nil" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/local_variables" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with a local variable read into another local variable" do
      let(:fixture) { "local_variable_read_into_another_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an assignment in the body of an if" do
      let(:fixture) { "assignment_in_body_of_if" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable assigned a 32-bit and then a 64-bit integer" do
      let(:fixture) { "local_variable_assigned_32_bit_and_then_64_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable assigned an 8-bit and then a 16-bit unsigned integer" do
      let(:fixture) { "local_variable_assigned_8_bit_and_then_16_bit_unsigned_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with local variables read after an assignment in one branch, in both branches and in their own value" do
      let(:fixture) { "local_variables_read_after_assignment_in_branches_and_in_own_value" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments to an unassigned local variable and to a local variable that holds nil" do
      let(:fixture) { "logical_assignments_to_unassigned_local_variable_and_to_one_that_holds_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with local variables read after or-assignments to an unassigned variable and to one that may be nil" do
      let(:fixture) { "local_variables_read_after_or_assignments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a parameter read after its default assigns nil to it and then gives an integer" do
      let(:fixture) { "parameter_read_after_its_default_value_assigns_nil_to_it" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with local variables read after an assignment of an integer, of nil and in a modifier if" do
      let(:fixture) { "local_variables_read_after_assignments_of_integer_of_nil_and_in_modifier_if" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable assigned in the condition of a when and read in its body and after the case" do
      let(:fixture) { "local_variable_assigned_in_condition_of_when" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with local variables read in and after loops that assign, break and skip with next" do
      let(:fixture) { "local_variables_read_in_and_after_loops" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with local variables read after && and || whose right sides assign nil and then break" do
      let(:fixture) { "local_variables_read_after_logical_operators_that_assign_nil_and_break" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable read after an && whose right side returns and then assigns nil" do
      let(:fixture) { "local_variable_read_after_logical_and_that_returns_and_then_assigns_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable read after an if whose condition assigns nil and whose branches both return" do
      let(:fixture) { "local_variable_read_after_if_whose_branches_both_return" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable assigned a value that never ends and then read" do
      let(:fixture) { "local_variable_assigned_value_that_never_ends" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

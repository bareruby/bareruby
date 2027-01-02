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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/conditions_and_loops" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with if expressions whose branches give nil, two integer widths, and a boolean and nil" do
      let(:fixture) { "if_expressions_whose_branches_give_different_types" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with methods whose if has a branch that returns" do
      let(:fixture) { "methods_whose_if_has_branch_that_returns" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with && and || whose left sides are never falsy, always nil, a boolean, and an assignment on the right" do
      let(:fixture) { "logical_operators_with_different_left_sides" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a case that matches its value with === and a case without a value" do
      let(:fixture) { "case_with_value_and_case_without_value" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with loops that end with break and a value, that skip with next, and that assign in their body" do
      let(:fixture) { "loops_that_break_with_value_skip_with_next_and_assign" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that returns nil after an if whose branches both return an integer" do
      let(:fixture) { "method_that_returns_nil_after_if_whose_branches_return_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method whose body ends with an if whose branches both return an integer" do
      let(:fixture) { "method_that_ends_with_if_whose_branches_return_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with ifs and a while whose conditions are an integer and nil" do
      let(:fixture) { "ifs_and_while_whose_conditions_are_integer_and_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with && whose left sides are nil and true" do
      let(:fixture) { "logical_and_whose_left_sides_are_nil_and_true" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a while whose body breaks in the else of an if whose condition is an integer" do
      let(:fixture) { "while_that_breaks_in_else_of_if_whose_condition_is_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a while whose condition is true and an if whose condition is false" do
      let(:fixture) { "while_whose_condition_is_true_and_if_whose_condition_is_false" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a safe navigation call on nil whose argument assigns a local variable read after it" do
      let(:fixture) { "safe_navigation_call_on_nil_whose_argument_assigns_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an if, a while and an && whose conditions are empty parentheses" do
      let(:fixture) { "if_while_and_logical_and_whose_conditions_are_empty_parentheses" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }

  let(:bareruby_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }

  describe "#run" do
    subject(:dump) { described_class.new(bareruby_ast).run.result.dump }

    let(:fixtures_path) { "../../../../fixtures/bareruby/compiler/pass/brast/desugar_bareruby_ast" }
    let(:fixtures) { File.expand_path(fixtures_path, __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with an if without syntax sugar" do
      let(:fixture) { "if_without_syntax_sugar" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an unless with else" do
      let(:fixture) { "unless_with_else" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an unless without else" do
      let(:fixture) { "unless_without_else" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an unless in the body of an unless" do
      let(:fixture) { "unless_in_body_of_unless" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a modifier unless in a method body" do
      let(:fixture) { "modifier_unless_in_method_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a rescue modifier" do
      let(:fixture) { "rescue_modifier" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class with a superclass whose body reads a constant" do
      let(:fixture) { "class_with_superclass_whose_body_reads_constant" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to an attribute, to an index and to an attribute with safe navigation" do
      let(:fixture) { "assignments_to_attributes_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments of two parenthesized statements and none to an attribute and to an index" do
      let(:fixture) { "assignments_of_parenthesized_statements_to_attribute_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments to a local, an instance, a global, a class variable and constants" do
      let(:fixture) { "operator_assignments_to_variables_and_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:fixture) { "operator_assignments_to_attributes_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments of parenthesized statements to an instance variable and to an attribute" do
      let(:fixture) { "operator_assignments_of_parenthesized_statements" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an operator assignment to an attribute in the default value of a parameter" do
      let(:fixture) { "operator_assignment_to_attribute_in_default_value_of_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments to a local, an instance, a global, a class variable and a constant" do
      let(:fixture) { "logical_assignments_to_variables_and_constant" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:fixture) { "logical_assignments_to_attributes_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with logical assignments of parenthesized statements to an instance variable and to an attribute" do
      let(:fixture) { "logical_assignments_of_parenthesized_statements" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class without a superclass" do
      let(:fixture) { "class_without_superclass" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol passed to a method that yields" do
      let(:fixture) { "symbol_passed_to_method_that_yields" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol after other statements passed as a block" do
      let(:fixture) { "symbol_after_other_statements_passed_as_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol passed to a method that yields different numbers of values" do
      let(:fixture) { "symbol_passed_to_method_that_yields_different_numbers_of_values" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol passed to a method that yields a keyword argument" do
      let(:fixture) { "symbol_passed_to_method_that_yields_keyword" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol passed as a Proc that takes a block" do
      let(:fixture) { "symbol_passed_as_proc_that_takes_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Symbol passed to lambda" do
      let(:fixture) { "symbol_passed_to_lambda" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#run read by to_tree" do
    include BrastTree

    subject(:tree) { described_class.new(bareruby_ast).run.result.to_tree }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }

    context "with a rescue modifier whose rescue expression retries" do
      let(:source) { "1 rescue (2; retry)" }

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a rescue modifier that retries in the rescue expression of another one that retries" do
      let(:source) { "1 rescue ((2 rescue retry); retry)" }

      let(:begin_nodes) { nodes_of_kind(tree, :begin) }
      let(:retry_nodes) { nodes_of_kind(tree, :retry) }
      let(:retry_targets) { retry_nodes.map { it[:fields].fetch(:target) } }

      it { expect(retry_targets).to match([begin_nodes.fetch(1).fetch(:id), begin_nodes.fetch(0).fetch(:id)]) }
    end

    context "with a rescue modifier whose rescue expression retries the begin of a rescue clause in it" do
      let(:source) { <<~RUBY }
        1 rescue begin
          2
        rescue
          retry
        end
      RUBY

      let(:inner_begin_node) { nodes_of_kind(tree, :begin).fetch(1) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(inner_begin_node.fetch(:id)) }
    end
  end
end

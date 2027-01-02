# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:main_source) { files.fetch("main.cpp") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/conditions", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with ifs whose values are discarded, with an elsif and a return in a branch" do
      let(:fixture) { "ifs_whose_values_are_discarded" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose values a local variable, a return and the last statement of a method take" do
      let(:fixture) { "ifs_whose_values_variable_and_return_take" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose conditions are Bool?, an integer that may be nil, nil, integers and two statements" do
      let(:fixture) { "ifs_whose_conditions_are_not_bool" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose values an argument and the value of an assignment take" do
      let(:fixture) { "ifs_whose_values_argument_and_value_of_assignment_take" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with cases without a value whose values are discarded, assigned and passed" do
      let(:fixture) { "cases_without_value" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with && and || whose values are discarded, assigned and passed and logical assignments" do
      let(:fixture) { "and_and_or_and_logical_assignments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that merge a 32-bit integer that may be nil with a 64-bit integer" do
      let(:fixture) { "ifs_that_merge_32_bit_integer_with_64_bit_integer" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in an argument after and before other arguments" do
      let(:fixture) { "ifs_that_return_in_argument_after_and_before_other_arguments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a case, an && and an || that return in an argument and an if that returns in an argument of nil" do
      let(:fixture) { "case_and_and_or_that_return_in_argument" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in a receiver" do
      let(:fixture) { "if_that_returns_in_receiver" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the value of an assignment inside an assignment and an argument" do
      let(:fixture) { "ifs_that_return_in_value_of_nested_assignment" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the condition of an if after a statement, of an elsif and of a second when" do
      let(:fixture) { "ifs_that_return_in_conditions" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return on the left of an && and an || whose values are passed, assigned and discarded" do
      let(:fixture) { "ifs_that_return_on_left_of_and_and_or" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in an argument of the value of a return" do
      let(:fixture) { "if_that_returns_in_argument_of_value_of_return" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

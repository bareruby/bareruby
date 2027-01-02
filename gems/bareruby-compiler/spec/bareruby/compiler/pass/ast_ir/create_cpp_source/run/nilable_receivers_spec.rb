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
    let(:fixtures) { File.expand_path("#{fixtures_path}/nilable_receivers", __dir__) }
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

    context "with calls that have a method both for the receiver and for nil" do
      let(:fixture) { "calls_that_have_method_both_for_receiver_and_for_nil" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that have a method only for the receiver or only for nil" do
      let(:fixture) { "calls_that_have_method_only_for_receiver_or_only_for_nil" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with safe navigation on receivers that may be nil, are nil or are never nil" do
      let(:fixture) { "safe_navigation" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to attributes as values and as statements" do
      let(:fixture) { "assignments_to_attributes_as_values_and_as_statements" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to attributes of receivers that may be nil" do
      let(:fixture) { "assignments_to_attributes_of_receivers_that_may_be_nil" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the receivers and arguments of calls whose receivers may be nil" do
      let(:fixture) { "ifs_that_return_in_receivers_and_arguments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arguments that return in calls whose receivers may be nil" do
      let(:fixture) { "arguments_that_return_in_calls_whose_receivers_may_be_nil" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

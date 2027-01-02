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
    let(:fixtures) { File.expand_path("#{fixtures_path}/expanded_blocks", __dir__) }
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

    context "with calls whose blocks are expanded, used as statements, a written value and a returned value" do
      let(:fixture) { "calls_whose_blocks_are_expanded" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with blocks that break out of their calls or go to their next runs" do
      let(:fixture) { "blocks_that_break_or_go_to_their_next_runs" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with grouped statements and expanded calls used as arguments, conditions and a left side of &&" do
      let(:fixture) { "expanded_calls_used_as_arguments_and_conditions" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

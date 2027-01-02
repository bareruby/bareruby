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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/literals" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with an integer literal of the largest 32-bit value" do
      let(:fixture) { "largest_32_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an integer literal of the smallest 32-bit value" do
      let(:fixture) { "smallest_32_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an integer literal beyond 32 bits" do
      let(:fixture) { "integer_beyond_32_bits" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a float literal" do
      let(:fixture) { "float" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with true" do
      let(:fixture) { "true" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with false" do
      let(:fixture) { "false" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with nil" do
      let(:fixture) { "nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with string and symbol literals" do
      let(:fixture) { "strings_and_symbols" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an interpolated string of an integer, a string, values that may be nil and empty statements" do
      let(:fixture) { "interpolated_string_of_integer_string_nilable_values_and_empty_statements" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an interpolated string of a value of a child class of String" do
      let(:fixture) { "interpolated_string_of_value_of_child_class_of_string" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with range literals with both ends, without an end, without a beginning and with a call on a range" do
      let(:fixture) { "ranges" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a range literal whose beginning returns from the method" do
      let(:fixture) { "range_whose_beginning_returns" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

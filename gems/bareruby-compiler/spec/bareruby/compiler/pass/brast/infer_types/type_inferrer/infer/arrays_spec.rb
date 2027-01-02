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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/arrays" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with array literals of integers, an integer and nil, no elements, words and an array" do
      let(:fixture) { "array_literals_of_integers_nil_words_arrays_and_no_elements" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an array literal whose element returns from the method" do
      let(:fixture) { "array_literal_whose_element_returns" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with arrays of an integer and of nil that one variable may hold and an array of arrays" do
      let(:fixture) { "arrays_of_integer_and_of_nil_in_one_variable_and_array_of_arrays" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads, writes and the length of an array through two variables and a read of an empty array" do
      let(:fixture) { "reads_writes_and_length_of_array_through_two_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with arrays that copies of one method make for an integer and a float and their lengths" do
      let(:fixture) { "arrays_and_lengths_from_copies_of_method_for_integer_and_float" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of arrays that copies of one method make from integers and from floats" do
      let(:fixture) { "reads_of_arrays_from_copies_of_method_for_integers_and_floats" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that calls itself with an array it makes" do
      let(:fixture) { "method_that_calls_itself_with_array_it_makes" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with yields of an array to blocks that take two, one, a comma, defaults and a keyword" do
      let(:fixture) { "yields_of_array_to_blocks_with_different_parameters" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

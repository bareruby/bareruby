# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }
  before { described_class.new(root, definitions).infer }

  let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
  let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
  let(:root) { bareruby_ast.root }
  let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

  describe "#infer" do
    subject(:dump) { bareruby_ast.dump }

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/lambdas" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with lambdas that lambda and -> make and calls of lambda without a block literal" do
      let(:fixture) { "lambdas_from_lambda_and_arrow_and_calls_of_lambda_without_block_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with lambdas that calls and a yield pass a number of arguments they do not take" do
      let(:fixture) { "lambdas_that_receive_wrong_number_of_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with returns, breaks and nexts that end lambdas" do
      let(:fixture) { "returns_breaks_and_nexts_that_end_lambdas" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with lambdas whose calls pass, omit and do not take their keyword and positional arguments" do
      let(:fixture) { "lambdas_with_keyword_and_positional_arguments" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    context "with a lambda that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        ->(x = (y = x; 3)) { y }.call
      RUBY

      let(:lambda_node) { nodes_of_kind(tree, :lambda).fetch(0) }
      let(:reads) { nodes_of_kind(lambda_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end
  end
end

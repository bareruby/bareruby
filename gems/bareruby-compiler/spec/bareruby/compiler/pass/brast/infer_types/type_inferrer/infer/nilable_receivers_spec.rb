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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/nilable_receivers" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with calls on a receiver that may be nil of a method NilClass defines and of a method it does not" do
      let(:fixture) { "calls_of_method_nil_class_defines_and_of_method_it_does_not" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with safe navigation calls on a receiver that may be nil, on an integer and on nil" do
      let(:fixture) { "safe_navigation_calls_on_nilable_receiver_integer_and_nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method with an integer and with integers of two widths that may be nil" do
      let(:fixture) { "calls_with_integer_and_with_nilable_integers_of_two_widths" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method in a loop with a local variable that holds nil and then an integer" do
      let(:fixture) { "call_in_loop_with_local_variable_that_holds_nil_and_then_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls on a receiver that may be nil whose paths do not take the arguments" do
      let(:fixture) { "calls_whose_receiver_paths_do_not_take_arguments" }

      it { is_expected.to eq(expected_dump) }
    end
  end
end

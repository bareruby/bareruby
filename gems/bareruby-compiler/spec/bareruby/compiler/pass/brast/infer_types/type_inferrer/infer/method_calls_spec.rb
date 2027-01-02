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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/method_calls" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with a call of a method defined at the top level" do
      let(:fixture) { "call_of_top_level_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call on an integer of a method of Integer" do
      let(:fixture) { "call_on_integer_of_method_of_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method that two modules included one after the other define" do
      let(:fixture) { "call_of_method_that_two_included_modules_define" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method that undef_method removes after an included module defines it" do
      let(:fixture) { "call_of_method_that_undef_method_removes" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call whose receiver class is not defined" do
      let(:fixture) { "call_whose_receiver_class_is_not_defined" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method that returns a value with return" do
      let(:fixture) { "call_of_method_that_returns_with_return" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method with an empty body" do
      let(:fixture) { "call_of_method_with_empty_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method on an argument whose type is not decided" do
      let(:fixture) { "call_on_argument_whose_type_is_not_decided" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method on a 32-bit and then on a 64-bit integer" do
      let(:fixture) { "calls_on_32_bit_and_then_64_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method that returns a 32-bit integer with return and ends with a 64-bit integer" do
      let(:fixture) { "call_of_method_that_returns_32_bit_and_ends_with_64_bit_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method with a parameter with a default value between two required parameters" do
      let(:fixture) { "call_of_method_with_default_value_between_required_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a default value that calls a method on the receiver without naming it" do
      let(:fixture) { "default_value_that_calls_method_without_receiver" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call that passes an argument that never ends" do
      let(:fixture) { "call_that_passes_argument_that_never_ends" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that returns a value that never ends" do
      let(:fixture) { "method_that_returns_value_that_never_ends" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a parameter whose default value never ends and that is read in the body" do
      let(:fixture) { "parameter_whose_default_value_never_ends" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls that pass a number of positional arguments the method does not take" do
      let(:fixture) { "calls_with_wrong_number_of_positional_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls that pass keyword arguments the method does not take and miss a required one" do
      let(:fixture) { "calls_with_unknown_and_missing_keyword_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method that forwards arguments with ... and a call that misses its parameter" do
      let(:fixture) { "calls_of_method_that_forwards_its_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call that passes too many arguments to a method whose first tuple is left out at the end" do
      let(:fixture) { "call_with_too_many_arguments_whose_first_tuple_is_left_out" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }

    context "with a default value that is its own parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = x) = x
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a default value of a keyword parameter that is its own parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m(k: k) = k
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a default value that reads its own parameter before the value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = (y = x; 3))
          x
          y
        end
        m
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:method_scope) { children(statements.fetch(2), :body).fetch(0) }
      let(:variables) { children(method_scope, :variables).select { %i[x y].include?(it[:fields].fetch(:name)) } }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 nil]) }
      it { expect(variables.map { it[:fields].fetch(:type) }).to eq(%i[Int32? nil]) }
    end

    context "with a default value that assigns its own parameter in a branch before it reads it" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c, x = (x = 1 if c; y = x; 3)) = y
        m(true)
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Bool Int32? Int32?]) }
    end
  end
end

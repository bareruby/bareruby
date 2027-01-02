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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/supers" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with super without arguments, with arguments and with a module, from classes three deep" do
      let(:fixture) { "super_from_classes_three_deep" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments and with arguments whose method does not take their number" do
      let(:fixture) { "super_whose_method_does_not_take_number_of_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super outside a method and super whose ancestors define no method or remove it with undef_method" do
      let(:fixture) { "super_outside_method_and_super_without_method_of_ancestors" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments and super with ... in methods that forward their arguments with ..." do
      let(:fixture) { "super_in_methods_that_forward_their_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without a block in methods given a block, no block and a block in a named parameter" do
      let(:fixture) { "super_without_block_in_methods_given_block_no_block_and_named_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without a block in methods given a Proc that may be nil and an integer with &" do
      let(:fixture) { "super_without_block_in_methods_given_nilable_proc_and_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super with a block literal, with a Proc and nil given with & and with a block that breaks" do
      let(:fixture) { "super_with_block_literal_proc_nil_and_block_that_breaks" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super with a block literal to a method that keeps the block in a named parameter" do
      let(:fixture) { "super_with_block_literal_to_method_that_keeps_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super to lambda with a block literal that returns and without a block" do
      let(:fixture) { "super_to_lambda_with_and_without_block_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments to a native method with an argument that may be nil and a row for nil" do
      let(:fixture) { "super_without_arguments_to_native_method_with_nilable_argument" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    context "with a super in a default value that passes its own parameter and the one after it" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(a, x = 7, y = 8) = 9
        end
        class Integer
          def m(a, x = super, y = 5) = x
        end
        5.m(1)
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Int32 nil nil]) }
      it { expect(super_node[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with a super in a default value that passes keyword parameters whose default values are literals" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(x = 7, i: 1, f: 1.5, s: :a, t: true, u: false, n: nil) = 9
        end
        class Integer
          def m(x = super, i: 1, f: 1.5, s: :a, t: true, u: false, n: nil) = x
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 Float Symbol Bool Bool nil]) }
    end

    context "with a super in a default value that passes parameters whose default values are not assigned first" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(x = 7, y = 8, k: 1, s: 2, c: 3) = 9
        end
        ONE = 1
        class Integer
          def m(x = super, y = 1, k: ONE, s: "a", c: k) = x
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil nil nil nil]) }
    end

    context "with a super in the default value of a keyword parameter before one whose default value is a literal" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(j: 7, k: 8) = 9
        end
        class Integer
          def m(j: super, k: 1) = j
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }
      let(:variables) { nodes_of_kind(tree, :variable_definition).select { it[:fields].fetch(:name) == :k } }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32]) }
      it { expect(variables.filter_map { it[:fields].fetch(:type) }.uniq).to eq(%i[Int32]) }
    end
  end
end

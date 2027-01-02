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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/blocks" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with methods that yield to blocks returning different types" do
      let(:fixture) { "methods_that_yield_to_blocks_returning_different_types" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that yields without a block" do
      let(:fixture) { "method_that_yields_without_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks that take fewer and more parameters than the yields pass" do
      let(:fixture) { "blocks_that_take_fewer_and_more_parameters_than_yields_pass" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a block that reads and assigns a local variable outside it" do
      let(:fixture) { "block_that_reads_and_assigns_local_variable_outside_it" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a block whose local variable is assigned before and after it is read" do
      let(:fixture) { "block_whose_local_variable_is_assigned_before_and_after_read" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks that return, break and go to the next run" do
      let(:fixture) { "blocks_that_return_break_and_go_to_next_run" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that yields and a method that returns the block it receives" do
      let(:fixture) { "method_that_yields_and_method_that_returns_its_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks that return the same type and take different numbers of parameters" do
      let(:fixture) { "blocks_that_return_same_type_and_take_different_numbers_of_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks passed to a method without a block parameter and to a method that is not defined" do
      let(:fixture) { "blocks_passed_to_method_without_block_parameter_and_to_undefined_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks that take keyword parameters from yields that pass and omit their keyword" do
      let(:fixture) { "blocks_that_take_keyword_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with blocks that yields pass no required keyword, an unknown keyword and a keyword they do not take" do
      let(:fixture) { "blocks_whose_yields_pass_wrong_keywords" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that yields a keyword to blocks that take it, take no keyword and take another keyword" do
      let(:fixture) { "method_that_yields_keyword_to_blocks_with_different_keywords" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that yields to blocks returning Procs that take keyword parameters of different names" do
      let(:fixture) { "method_that_yields_to_blocks_returning_procs_with_different_keywords" }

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
    let(:variable_definitions) { children(scope, :variables) }

    context "with a block that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m do |x = (y = x; 3)|
          x
          y
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 nil]) }
    end

    context "with a block whose keyword parameter is its own default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { |k: k| k }
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with yields that pass and leave out an argument of a block that reads its parameter in its default" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          yield
          yield(1.5)
        end
        m do |x = (y = x; z = 2; 3.5)|
          x
          y
          z
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Float nil Int32?]) }
    end

    context "with a yield of an array to a block that reads the second parameter in its default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield([1, 2])
        m do |a, b = (y = b; 3)|
          a
          b
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32? Int32]) }
    end

    context "with a yield of an array or nil to a block whose first parameter has a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c) = yield(c ? [1, 2] : nil)
        m(true) { |a = 3, b| a }
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Bool Int32?]) }
    end

    context "with a yield to blocks of which one returns an integer and one returns nil" do
      let(:source) { <<~RUBY }
        #{prelude}def each2(&b)
          x = yield
        end
        def w(x)
          k = x
          each2 { k = x; k }
        end
        w(1)
        w(nil)
      RUBY

      let(:yield_node) { nodes_of_kind(tree, :yield).fetch(0) }
      let(:blocks) { nodes_of_kind(tree, :block) }

      it { expect(yield_node[:fields].fetch(:callees)).to match_array(blocks.map { it.fetch(:id) }) }
      it { expect(yield_node[:fields].fetch(:type)).to eq(:Int32?) }
    end

    context "with a method that forwards blocks returning different types with ..." do
      let(:source) { <<~RUBY }
        #{prelude}def go(n) = yield(n)
        def forward(...) = go(...)
        x = forward(1) { |a| a }
        y = forward(1) { |a| 2.5 }
      RUBY

      let(:blocks) { nodes_of_kind(tree, :block) }
      let(:block_parameters) { blocks.map { nodes_of_kind(it, :local_variable_read) }.fetch(0) }

      it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Float]) }
      it { expect(block_parameters.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
    end

    context "with yields to blocks that take a block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m { |x, &b| b }
        m(&->(x, &b) { b })
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil]) }
    end

    context "with a block that takes a parameter with a default value before one without" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (yield(1); yield(1, true); yield(1, 2, true))
        m { |a, b = 6, c| a }
      RUBY

      let(:block_node) { children(statements.fetch(3), :block).fetch(0) }
      let(:block_definitions) { children(children(block_node, :body).fetch(0), :variables) }
      let(:named_types) { block_definitions.map { |node| node[:fields].values_at(:name, :type) } }

      it { expect(named_types).to eq([%i[a Int32], %i[b Int32], %i[c Bool?], [nil, :Int32]]) }
    end
  end
end

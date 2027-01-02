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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/rescue_clauses" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with a rescue modifier whose rescue clause no exception reaches" do
      let(:fixture) { "rescue_modifier_whose_rescue_clause_no_exception_reaches" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a rescue clause that reads its exception only inside it" do
      let(:fixture) { "rescue_clause_that_reads_its_exception_inside_it" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with two rescue clauses that read the same exception variable only inside them" do
      let(:fixture) { "two_rescue_clauses_that_read_same_exception_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a rescue clause inside a rescue clause that reads the outer exception" do
      let(:fixture) { "rescue_clause_inside_rescue_clause_that_reads_outer_exception" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a rescue clause whose exception variable is read after the begin" do
      let(:fixture) { "rescue_clause_whose_exception_variable_is_read_after_begin" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method defined inside a rescue clause" do
      let(:fixture) { "method_defined_inside_rescue_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a local variable that each copy of a rescue clause writes with its own type and then reads" do
      let(:fixture) { "local_variable_that_copies_of_rescue_clause_write_with_own_types" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with locals a rescue clause reads before writing them, reads after the begin or takes as parameters" do
      let(:fixture) { "locals_read_before_written_read_after_begin_and_taken_as_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with locals a rescue clause writes on every way that reaches a read of them" do
      let(:fixture) { "locals_written_on_every_way_to_read" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with locals a rescue clause writes on some ways that reach a read of them" do
      let(:fixture) { "locals_written_on_some_ways_to_read" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with locals a rescue clause writes and then reads in a block and in a lambda" do
      let(:fixture) { "locals_written_and_then_read_in_block_and_lambda" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with locals used up by side-by-side rescue clauses, by an inner clause and by an outer and an inner one" do
      let(:fixture) { "locals_used_up_by_side_by_side_and_nested_rescue_clauses" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with begins whose else and rescue clauses give their types and the variables at the raise" do
      let(:fixture) { "begins_whose_else_and_rescue_clauses_give_their_types" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with rescue clauses that the exceptions of an earlier round reached and a later round does not" do
      let(:fixture) { "rescue_clauses_that_only_earlier_round_reaches" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    context "with begins that end normally, through a rescue clause, through an else and never" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        c = true
        begin
          c ? raise(Boom) : 1
        rescue Boom
          nil
        end
        begin
          1
        rescue Boom
          nil
        else
          2.5
        end
        def ended
          begin
            raise Boom
          ensure
            1
          end
        end
        begin
          ended
        rescue Boom
          true
        end
      RUBY

      let(:begin_types) { nodes_of_kind(tree, :begin).map { it[:fields].fetch(:type) } }

      it { expect(begin_types).to match(%i[Int32? Float never Bool]) }
    end

    context "with rescue clauses before and after the one that catches the exception and without an exception" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class Bar < Exception
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Bar
          1
        rescue Foo
          2
        rescue Nope
          3
        end
        begin
          4
        rescue Foo
          5
        end
      RUBY

      let(:exceptions) { nodes_of_kind(tree, :rescue).map { it[:blocks].fetch(:exceptions) } }

      it { expect(exceptions.map { it[:reachable] }).to eq([true, true, false, false]) }
    end
  end
end

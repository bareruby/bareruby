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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/constants" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with a call on a constant that the parent of the class around the read defines" do
      let(:fixture) { "call_on_constant_that_parent_of_class_around_read_defines" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call on a constant that a module included in the module around the read defines" do
      let(:fixture) { "call_on_constant_that_module_included_around_read_defines" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of a top-level constant from a module, through a class and with ::" do
      let(:fixture) { "reads_of_top_level_constant_from_module_through_class_and_from_top_level" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of a constant before and after the class around them assigns it" do
      let(:fixture) { "reads_of_constant_before_and_after_class_assigns_it" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to constants through a class, with :: and in a singleton class body" do
      let(:fixture) { "assignments_to_constants_through_class_from_top_level_and_in_singleton_class_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an or-assignment, an and-assignment and an operator assignment to constants of a class" do
      let(:fixture) { "logical_and_operator_assignments_to_constants_of_class" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  # Long examples keep all checks for one input together so the compiler runs once per input.
  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }

    context "with an or-assignment and an and-assignment to a constant that holds nil" do
      let(:source) { <<~RUBY }
        #{prelude}X = nil
        X ||= 4
        X &&= nil
      RUBY

      let(:or_write_node) { statements.fetch(3) }
      let(:and_write_node) { statements.fetch(4) }
      let(:constant_target_node) { children(or_write_node, :target).fetch(0) }
      let(:constant_target_node2) { children(and_write_node, :target).fetch(0) }

      it do
        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32?)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:fields].fetch(:type)).to eq(:nil)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32?)
      end
    end

    context "with an or-assignment of a class and an and-assignment of nil to the constant of the class" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
        end
        Foo ||= Foo
        Foo &&= nil
      RUBY

      let(:or_write_node) { statements.fetch(3) }
      let(:and_write_node) { statements.fetch(4) }

      it do
        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:fields].fetch(:type)).to eq(:nil)
      end
    end

    context "with a read and an assignment of constants through a method that returns a class or nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          A = 1
        end
        def foo(c) = c ? Foo : nil
        foo(true)::A
        foo(true)::B = 2
        Foo::B
      RUBY

      let(:constant_read_node) { statements.fetch(4) }
      let(:constant_target_node) { children(statements.fetch(5), :target).fetch(0) }
      let(:constant_read_node2) { statements.fetch(6) }

      it do
        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node[:fields].fetch(:type)).to eq(:Int32)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with a rescue clause that names a constant that holds an exception class and then nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        Caught = StandardError
        begin
          Primitive.raise_exception(StandardError)
        rescue Caught
          1
        end
        Caught = nil
      RUBY

      let(:begin_node) { statements.fetch(5) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }

      it do
        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:StandardError)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
      end
    end

    context "with an assignment of nil to the constant of a class between reads of the constant" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          A = 1
          def self.a = 2
        end
        Foo::A
        Foo.a
        Foo = nil
        Foo ? 1 : 2
      RUBY

      let(:constant_read_node) { statements.fetch(3) }
      let(:constant_read_node2) { children(constant_read_node, :receiver).fetch(0) }
      let(:call_node) { statements.fetch(4) }
      let(:constant_read_node3) { children(call_node, :receiver).fetch(0) }
      let(:constant_target_node) { children(statements.fetch(5), :target).fetch(0) }
      let(:if_node) { statements.fetch(6) }
      let(:constant_read_node4) { children(if_node, :predicate).fetch(0) }

      it do
        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")
      end
    end
  end
end

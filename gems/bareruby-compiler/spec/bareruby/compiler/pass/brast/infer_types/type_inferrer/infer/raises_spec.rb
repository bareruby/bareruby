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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/raises" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with raise exceptions of nothing, a message, a class, a class and a message, an exception and 1" do
      let(:fixture) { "raises_of_nothing_message_class_exception_and_integer" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with exceptions from methods that rescue clauses catch in order and a clause no exception reaches" do
      let(:fixture) { "exceptions_from_methods_that_rescue_clauses_catch_in_order" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with exceptions from a yielded block, a called Proc, super, Class#new and the initialize of a raise" do
      let(:fixture) { "exceptions_from_block_proc_super_new_and_initialize" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with raises without arguments inside and outside rescue clauses and in a method a rescue clause calls" do
      let(:fixture) { "raises_without_arguments_inside_and_outside_rescue_clauses" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with exceptions from a statement after one that never ends and from a branch that is not reached" do
      let(:fixture) { "exceptions_from_statement_and_branch_that_are_not_reached" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with raises of nilable values and of a class whose initialize rejects the message" do
      let(:fixture) { "raises_of_nilable_values_and_of_class_whose_initialize_rejects_message" }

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

    context "with a method that forwards its arguments to a raise" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        begin
          raise Boom
        rescue Boom => e
          e
        end
      RUBY

      let(:raise_method) { nodes_of_kind(tree, :method_definition).find { it[:fields].fetch(:name) == :raise } }
      let(:parameter) { children(raise_method, :positional_parameters).fetch(0) }
      let(:raise_node) { nodes_of_kind(raise_method, :raise_exception).fetch(0) }
      let(:argument) { children(raise_node, :arguments).fetch(0) }
      let(:argument_value) { children(argument, :value).fetch(0) }
      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(raise_node[:fields].fetch(:exception_class)).to eq(:Boom) }
      it { expect(argument_value[:fields].fetch(:variable)).to eql(parameter[:fields].fetch(:variable)) }
      it { expect(rescue_node[:fields].fetch(:exception_class)).to eq(:Boom) }
      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(true) }
    end

    context "with raises of values that are not exceptions and that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        c = true
        Primitive.raise_exception(1) if c
        Primitive.raise_exception(c ? Foo : nil) if c
        Primitive.raise_exception(c ? 1 : nil) if c
        Primitive.raise_exception(Foo, "a") if c
        Primitive.raise_exception(Foo) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:failure_classes) { raises.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }

      it do
        expect(failure_classes)
          .to eq([[:TypeError, nil], [nil, :TypeError], %i[TypeError TypeError], [:ArgumentError, nil], [nil, nil]])
      end
    end

    context "with raises of a class with a message that is nil or may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message) = nil
        end
        class Foo < Exception
        end
        c = true
        Primitive.raise_exception(Foo, nil) if c
        Primitive.raise_exception(Foo, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Foo : nil, c ? "a" : nil) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }
      let(:parameters) { raises.map { |node| children(node, :arguments).fetch(1)[:fields].fetch(:parameter) } }
      let(:variables) { nodes_of_kind(tree, :variable_definition).to_h { |node| [node.fetch(:id), node] } }
      let(:parameter_types) { variables.values_at(*parameters).map { |node| node[:fields].fetch(:type) } }

      it { expect(exception_classes).to eq(%i[Foo Foo Foo]) }
      it { expect(failure_classes).to eq([[nil, nil], [nil, nil], [nil, :TypeError]]) }
      it { expect(parameter_types).to eq(%i[nil String? String?]) }
    end

    context "with raises of a class with messages that the types of its native initialize accept or reject" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Code < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(Text, "a") if c
        Primitive.raise_exception(Text, nil) if c
        Primitive.raise_exception(Code, "a") if c
        Primitive.raise_exception(Code, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Code : nil, "a") if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].fetch(:failure_class) } }

      it { expect(exception_classes).to eq(%i[Text Text Code Code Code]) }
      it { expect(failure_classes).to eq([nil, :TypeError, :TypeError, :TypeError, :TypeError]) }
    end

    context "with raises of classes that undefine initialize, inherit that and define it again" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class RuntimeError < Exception
          undef_method :initialize
        end
        class Foo < Exception
          undef_method :initialize
        end
        class Bar < Foo
        end
        class Baz < Foo
          def initialize = nil
        end
        c = true
        Primitive.raise_exception("a") if c
        Primitive.raise_exception(Foo) if c
        Primitive.raise_exception(Foo, "a") if c
        Primitive.raise_exception(Foo, nil) if c
        Primitive.raise_exception(Foo, c ? "a" : nil) if c
        Primitive.raise_exception(c ? Foo : nil) if c
        Primitive.raise_exception(Bar) if c
        Primitive.raise_exception(Baz) if c
      RUBY

      let(:raises) { nodes_of_kind(tree, :raise_exception) }
      let(:exception_classes) { raises.map { |node| node[:fields].fetch(:exception_class) } }
      let(:failure_classes) { raises.map { |node| node[:fields].fetch(:failure_class) } }

      it { expect(exception_classes).to eq(%i[RuntimeError Foo Foo Foo Foo Foo Bar Baz]) }
      it do
        expect(failure_classes)
          .to eq([:NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError, :NoMethodError,
                  :NoMethodError, nil])
      end
    end

    context "with creations of classes with a message that may be nil and native rows of initialize" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
        end
        class TypeError < Exception
          def initialize = nil
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Name < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Note < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
          Primitive.native_def :initialize, function: :initialize_nil, returns: nil, parameters: { value: nil }
        end
        c = true
        Text.new(c ? "a" : nil)
        Name.new("a")
        Note.new(c ? "a" : nil)
        Primitive.raise_exception(Text, c ? "a" : nil) if c
        Primitive.raise_exception(Name, "a") if c
        Primitive.raise_exception(Note, c ? "a" : nil) if c
      RUBY

      let(:methods) { nodes_of_kind(tree, :method_definition).to_h { |node| [node.fetch(:id), node[:fields]] } }
      let(:functions) { methods.transform_values { |fields| fields[:function] } }
      let(:failure_names) { children(tree, :failures).to_h { |node| [node.fetch(:id), node[:fields].fetch(:name)] } }
      let(:creations) { %i[new_instance raise_exception].map { |kind| nodes_of_kind(program, kind) } }
      let(:paths) { creations.map { |nodes| nodes.map { |node| children(node, :nil_argument_paths) } } }
      let(:rows) { paths.flatten.map { |path| path[:fields] } }
      let(:nil_rows) { rows.map { |fields| [fields.fetch(:nil_arguments), functions[fields[:callee]]] } }
      let(:failures) { creations.map { |nodes| nodes.map { |node| children(node, :failures) } } }
      let(:failure_ids) { failures.flatten.map { |node| node[:fields].fetch(:callee) } }

      it { expect(paths.map { |nodes| nodes.map(&:size) }).to eq([[1, 0, 1], [1, 0, 1]]) }
      it { expect(nil_rows).to eq([[[0], nil], [[0], :initialize_nil], [[0], nil], [[0], :initialize_nil]]) }
      it { expect(failures.map { |nodes| nodes.map(&:size) }).to eq([[1, 0, 0], [1, 0, 0]]) }
      it { expect(failure_names.values_at(*failure_ids)).to eq(%i[TypeError TypeError]) }
    end

    context "with rescue clauses for creations of classes with a message that may or may not be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
        end
        class TypeError < Exception
          def initialize = nil
        end
        class Text < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        class Name < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: String }
        end
        c = true
        begin
          Text.new(c ? "a" : nil)
        rescue TypeError
          nil
        end
        begin
          Primitive.raise_exception(Text, c ? "a" : nil)
        rescue TypeError
          nil
        end
        begin
          Name.new("a")
        rescue TypeError
          nil
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it { expect(rescues.map { |node| node[:blocks][:statements][:reachable] }).to eq([true, true, false]) }
    end

    context "with a rescue clause for a raise whose message a native initialize rejects" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class Code < Exception
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        begin
          Primitive.raise_exception(Code, "a")
        rescue Code
          nil
        end
      RUBY

      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(false) }
    end

    context "with a rescue clause for a raise of a class that undefines initialize" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
          undef_method :initialize
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Foo
          nil
        end
      RUBY

      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(false) }
    end

    context "with a raise without arguments directly inside a rescue clause" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class Foo < StandardError
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Foo
          Primitive.raise_exception
        end
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end

    context "with rescue clauses for an exception of a default value and for one that the body raises after it" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class Bar < Exception
        end
        def raiser(a = Primitive.raise_exception(Foo)) = Primitive.raise_exception(Bar)
        begin
          raiser
        rescue Bar
          nil
        rescue Foo
          nil
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it { expect(rescues.map { |node| node[:blocks][:statements][:reachable] }).to eq([false, true]) }
    end

    context "with a rescue clause around a block whose default value raises and one around the call of the Proc" do
      let(:source) { <<~RUBY }
        #{prelude}class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        pr = nil
        begin
          pr = proc { |a = Primitive.raise_exception(Foo)| a }
        rescue Foo
          nil
        end
        begin
          pr.call
        rescue Foo
          nil
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it { expect(rescues.map { |node| node[:blocks][:statements][:reachable] }).to eq([false, true]) }
    end

    context "with a rescue clause around a call that passes the parameter and one around a call that leaves it out" do
      let(:source) { <<~RUBY }
        #{prelude}class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        pr = proc { |a = Primitive.raise_exception(Foo)| a }
        begin
          pr.call(1)
        rescue Foo
          nil
        end
        begin
          pr.call
        rescue Foo
          nil
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it { expect(rescues.map { |node| node[:blocks][:statements][:reachable] }).to eq([false, true]) }
    end
  end
end

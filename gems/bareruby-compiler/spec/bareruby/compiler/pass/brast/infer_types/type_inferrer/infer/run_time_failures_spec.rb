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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/run_time_failures" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with calls whose receiver paths fail for a nil, a missing row or the arguments" do
      let(:fixture) { "calls_whose_receiver_paths_fail" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with interpolations whose to_s raises, is missing on the value or is missing on every way" do
      let(:fixture) { "interpolations_whose_to_s_raises_or_is_missing" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Proc calls and a yield that a literal rejects or a nil block fails" do
      let(:fixture) { "proc_calls_and_yield_that_fail" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of value constants, class constants and class variables of one and two owners" do
      let(:fixture) { "reads_of_constants_and_class_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an element write that may fall outside the array" do
      let(:fixture) { "element_write_that_may_fall_outside_array" }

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

    context "with calls whose value path or nil path fails at run time" do
      let(:source) { <<~RUBY }
        #{prelude}class NilClass
          def two(a, b = 2) = a
          def add(other) = other
        end
        class Integer
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
          def one = 1
          def two(a, b) = b
          def add_nil(other) = add(other)
        end
        class Exception
          def initialize = nil
        end
        class NameError < Exception
        end
        class NoMethodError < NameError
        end
        class ArgumentError < Exception
        end
        class TypeError < Exception
        end
        c = true
        y = c ? 1 : nil
        1.one
        y.one
        y.two(1)
        y.add(1.5)
        1.add(y)
        N = 1
        N
      RUBY

      let(:calls) { statements.select { it[:kind] == :call } }
      let(:failure_classes) { calls.map { |call| call[:fields].values_at(:failure_class, :nil_failure_class) } }
      let(:failures) { children(tree, :failures) }
      let(:failure_scopes) { failures.map { children(it, :body).fetch(0) } }
      let(:raises) { failure_scopes.map { children(it, :body).fetch(0) } }
      let(:failure_callees) { raises.map { it[:fields].fetch(:callee) } }
      let(:methods) { nodes_of_kind(tree, :method_definition).to_h { [it.fetch(:id), it] } }
      let(:scopes) { failure_callees.map { children(methods.fetch(it), :body).fetch(0) } }
      let(:receivers) { scopes.map { children(it, :variables).fetch(0) } }
      let(:failure_names) { %i[NoMethodError ArgumentError TypeError NameError] }

      it do
        expect(failure_classes)
          .to eq([[nil, nil], [nil, :NoMethodError], [:ArgumentError, nil], [:TypeError, nil], [nil, nil]])
      end

      it { expect(raises.map { it[:kind] }).to all(eq(:raise_exception)) }

      it { expect(raises.map { it[:fields].fetch(:exception_class) }).to eq(failure_names) }

      it { expect(failure_callees.map { methods.fetch(it)[:fields].fetch(:name) }).to all(eq(:initialize)) }
      it { expect(receivers.map { it[:fields].fetch(:type) }).to eq(failure_names) }
    end

    context "with expressions that raise an exception without a raise" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Exception
          def initialize = nil
        end
        class NameError < Exception
        end
        class NoMethodError < Exception
        end
        class ArgumentError < Exception
        end
        class LocalJumpError < Exception
        end
        class TypeError < Exception
        end
        class RuntimeError < Exception
        end
        class IndexError < Exception
        end
        class RangeError < Exception
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Numeric
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Integer < Numeric
          def add(other) = super(other)
          def one = 1
          def to_s = "1"
        end
        class A
          @@v = 1
          def self.read = @@v
        end
        class B < A
          @@v = 2
          def self.default = @@v ||= 3
        end
        c = true
        y = c ? 1 : nil
        y.one
        1.add(y)
        "\#{y}"
        [1, 2][0] = 3
        N &&= 2
        N = 1
        N
        A.read
        B.default
        a = 1.5
        a..2
        Primitive.raise_exception if c
        f = c ? ->(k: 1) { k } : ->(k:) { k }
        f.call
        def hand = yield
        hand(&(c ? proc { 1 } : nil))
        def back = proc { return 1 }
        back.call
        def keep(&b) = b
        keep { break 1 }.call
      RUBY

      let(:failure_names) { children(tree, :failures).to_h { [it.fetch(:id), it[:fields].fetch(:name)] } }
      let(:nodes) { expected_names.to_h { |kind, _names| [kind, nodes_of_kind(tree, kind)] } }
      let(:failures) { nodes.transform_values { |found| found.flat_map { children(it, :failures) } } }
      let(:names) { failures.transform_values { |found| found.map { failure_names[it[:fields].fetch(:callee)] } } }

      let(:expected_names) do
        {
          call: %i[NoMethodError], super: %i[TypeError], embedded_statements: %i[NoMethodError],
          primitive_call: %i[IndexError RangeError], and_write: %i[NameError], constant_read: %i[NameError],
          class_variable_read: %i[NameError], write: %i[RuntimeError], or_write: %i[RuntimeError],
          range: %i[ArgumentError], raise_exception: %i[RuntimeError], proc_call: %i[ArgumentError],
          yield: %i[LocalJumpError], return: %i[LocalJumpError], break: %i[LocalJumpError]
        }
      end

      it { expect(names).to eq(expected_names) }
    end

    context "with interpolations whose value or nil has no to_s" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = ""
        end
        class Float
          def to_s = ""
        end
        c = true
        "#{c ? 1 : nil}"
        "#{1.5}"
        "#{"a"}"
      RUBY

      let(:embedded) { nodes_of_kind(tree, :embedded_statements) }
      let(:failure_classes) { embedded.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }

      it { expect(failure_classes).to eq([[:NoMethodError, nil], [nil, nil], [nil, nil]]) }
    end

    context "with a raise without arguments in a method and a failure whose class the program does not define" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def again = Primitive.raise_exception
        N = 1
        N
        again
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[RuntimeError]) }
    end

    context "with a read of an array at an index that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class TypeError < Exception
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1, 2][true ? 1 : nil]
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[TypeError]) }
    end

    context "with a read of an array at an index that is never nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class TypeError < Exception
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1, 2][0]
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end

    context "with an assignment to an element of an array at an index that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class IndexError < Exception
        end
        class RangeError < Exception
        end
        class TypeError < Exception
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1, 2]
        a[true ? 1 : nil] = 3
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[TypeError IndexError RangeError]) }
    end

    context "with a range from a Float that a variable holds" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class ArgumentError < Exception
        end
        a = 1.5
        a..2
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[ArgumentError]) }
    end

    context "with ranges that have a literal, an integer or no value at each end" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class ArgumentError < Exception
        end
        a = 1.5
        b = 1
        1.5..2.5
        b..2.5
        nil..a
        a..
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end

    context "with failures whose exception class raises in initialize or takes two required arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class ArgumentError < Exception
          def initialize(message = nil) = Primitive.raise_exception(Foo)
        end
        class RuntimeError < Exception
          def initialize(message, code) = nil
        end
        class NilClass
          def one(value) = value
        end
        class Integer
          def one = 1
        end
        c = true
        y = c ? 1 : nil
        begin
          y.one
        rescue Foo
          2
        end
        Primitive.raise_exception
      RUBY

      let(:failures) { children(tree, :failures) }
      let(:raises) { failures.map { children(children(it, :body).fetch(0), :body).fetch(0) } }
      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(true) }
      it { expect(raises.map { it[:fields].fetch(:failure_class) }).to eq([nil, :ArgumentError]) }
    end

    context "with failures whose exception classes define an initialize that only a raise runs" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class NameError < Exception
          def initialize = Primitive.raise_exception(Foo)
        end
        class NoMethodError < Exception
          def initialize(code)
            @code = code
          end
          def code = @code
        end
        class Integer
          def one = 1
        end
        N = 1
        c = true
        y = c ? 1 : nil
        begin
          N
        rescue Foo
          2
        end
        begin
          y.one
        rescue NoMethodError => e
          e.code
        end
        NoMethodError.new(3).code
      RUBY

      let(:failures) { children(tree, :failures) }
      let(:raises) { failures.map { children(children(it, :body).fetch(0), :body).fetch(0) } }
      let(:failure_callees) { raises.map { it[:fields].fetch(:callee) } }
      let(:base_class) { nodes_of_kind(tree, :class).fetch(3) }
      let(:base_initializes) { nodes_of_kind(base_class, :method_definition).map { it.fetch(:id) } }
      let(:reads) { nodes_of_kind(tree, :instance_variable_read) }

      it { expect(nodes_of_kind(tree, :rescue).map { it[:blocks][:statements][:reachable] }).to eq([false, true]) }
      it { expect(raises.map { it[:fields].fetch(:failure_class) }).to all(be_nil) }
      it { expect(failure_callees).to eq(base_initializes) }
      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Int32?]) }
    end

    context "with failures whose exception classes undefine initialize" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class NameError < Exception
          undef_method :initialize
        end
        class NoMethodError < Exception
        end
        class RuntimeError < Exception
          undef_method :initialize
        end
        class TypeError < Exception
          undef_method :initialize
        end
        class Boom < Exception
        end
        N = 1
        def read = N
        def again = Primitive.raise_exception
        def raised(value) = Primitive.raise_exception(value)
        c = true
        begin
          read
          again
          raised(c ? Boom : nil)
        rescue TypeError
          1
        rescue RuntimeError
          2
        rescue NoMethodError
          3
        rescue NameError
          4
        end
      RUBY

      let(:failures) { children(tree, :failures) }
      let(:raises) { failures.map { children(children(it, :body).fetch(0), :body).fetch(0) } }
      let(:failure_callees) { raises.map { it[:fields].fetch(:callee) } }
      let(:methods) { nodes_of_kind(tree, :method_definition).to_h { [it.fetch(:id), it] } }
      let(:clauses) { nodes_of_kind(tree, :rescue) }
      let(:reached_clauses) { clauses.select { it[:blocks][:statements][:reachable] } }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[NameError RuntimeError TypeError]) }
      it { expect(raises.map { it[:fields].fetch(:exception_class) }).to eq(%i[NameError NoMethodError NoMethodError]) }
      it { expect(failure_callees.map { methods.dig(it, :fields, :name) }).to all(eq(:initialize)) }
      it { expect(reached_clauses.map { it[:fields].fetch(:exception_class) }).to eq(%i[NoMethodError NameError]) }
    end

    context "with a failure whose class undefines initialize in a program that does not define NoMethodError" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class TypeError < Exception
          undef_method :initialize
        end
        class Boom < Exception
        end
        begin
          Primitive.raise_exception(true ? nil : Boom)
        rescue TypeError
          1
        end
      RUBY

      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(children(tree, :failures)).to be_empty }
      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(false) }
    end
  end
end

# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      class Bang < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def bang = Primitive.raise_exception(Bang)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a yield without a value beside a value of another type" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def pick(n) = n < 1 ? run { |a = boom| 1.5 } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a yield with a value and a yield without a value" do
      let(:program_text) { <<~RUBY }
        def run(n)
          yield(7)
          n < 1 ? yield : 5
        end
        def pick(n)
          run(n) do |a = boom|
            show(a)
            1.5
          end
        end
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("7\n5\n7\n2\n") }
    end

    context "with a yield without a value in a method that calls itself with the block" do
      let(:program_text) { <<~RUBY }
        def run(n, &block)
          return run(n - 1, &block) if 3 < n
          n < 1 ? yield + 1 : yield(n) + 1
        end
        def pick(n)
          run(n) do |a = boom|
            show(a)
            a + 5
          end
        end
        show(pick(5))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("3\n9\n2\n") }
    end

    context "with default values before and after the one that raises" do
      let(:program_text) { <<~RUBY }
        def run(n) = n < 1 ? yield : 5
        def traced(n)
          show(n)
          n
        end
        def pick(n)
          run(n) do |a = traced(4), b = (a < 9 ? boom : bang), c = traced(6)|
            show(c)
            1.5
          end
        end
        def second(n) = n < 1 ? proc { |a, b = traced(a + 1), c = boom| 1.5 }.call(3) : 6
        begin
          pick(0)
        rescue Boom
          show(5)
        end
        begin
          second(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n5\n4\n2\n") }
    end

    context "with keyword parameters" do
      let(:program_text) { <<~RUBY }
        def run(n)
          yield(k: 6)
          n < 1 ? yield : 5
        end
        def pick(n)
          run(n) do |k: boom|
            show(k)
            1.5
          end
        end
        show(pick(3))
        begin
          run(0) { |k: boom| 1.5 }
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("6\n5\n2\n") }
    end

    context "with a Proc, a lambda and a lambda from Kernel#lambda" do
      let(:program_text) { <<~RUBY }
        def called(n) = n < 1 ? proc { |a = boom| 1.5 }.call : 5
        def literal(n) = n < 1 ? ->(a = boom) { return 1.5 }.call : 5
        def created(n) = n < 1 ? lambda { |a = boom| 1.5 }.call : 5
        show(called(3))
        begin
          called(0)
        rescue Boom
          show(1)
        end
        begin
          literal(0)
        rescue Boom
          show(2)
        end
        begin
          created(0)
        rescue Boom
          show(3)
        end
        ->(a = boom) { show(a) }.call(7)
      RUBY

      it { is_expected.to eq("5\n1\n2\n3\n7\n") }
    end

    context "with blocks of different types that one yield runs" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def pass(&block) = run(&block)
        begin
          pass { |a = boom| 1.5 }
        rescue Boom
          show(3)
        end
        begin
          pass { |a = bang| show(9) }
        rescue Bang
          show(2)
        end
        show(pass { |a = 4| a })
      RUBY

      it { is_expected.to eq("3\n2\n4\n") }
    end

    context "with a default value that yields to a block that always raises" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed(n) = run { |a = yield(n)| 1.5 }
        def add = run { |a = yield| a + 1 }
        def pick(n) = n < 1 ? fixed(n) { boom } : 5
        show(add { 6 })
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("7\n5\n2\n") }
    end

    context "with a default value that calls a Proc that always raises" do
      let(:program_text) { <<~RUBY }
        def fixed(stored) = ->(a = stored.call) { 1.5 }.call
        def pick(n) = n < 1 ? fixed(proc { boom }) : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a default value that raises on one path" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def pick(n) = run { |a = (n < 1 ? boom : 7)| a + 1 }
        show(pick(3))
        begin
          show(pick(0))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("8\n2\n") }
    end

    context "with a rescue clause and an ensure clause in the default value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def rescued = run { |a = begin; boom; rescue Boom; 4; end| a }
        def ensured(n) = n < 1 ? run { |a = begin; boom; ensure; show(6); end| 1.5 } : 5
        show(rescued)
        begin
          ensured(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n6\n2\n") }
    end

    context "with an assignment before the exception and an assignment in the body" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def pick(n)
          x = 3
          run do |a = (x = 7; boom)|
            x = nil
            1.5
          end
          4
        ensure
          show(x)
        end
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("7\n2\n") }
    end

    context "with the call in an argument, an assignment and a method with rescue and ensure clauses" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def itself_of(x) = 5
        def assigned(n)
          value = n
          value = run { |a = boom| 1.5 } if n < 1
          value
        end
        def rescued(n)
          n < 1 ? run { |a = boom| 1.5 } : 5
        rescue Boom
          4
        ensure
          show(6)
        end
        begin
          show(itself_of(run { |a = boom| 1.5 }))
        rescue Boom
          show(2)
        end
        begin
          show(assigned(0))
        rescue Boom
          show(3)
        end
        show(rescued(0))
      RUBY

      it { is_expected.to eq("2\n3\n6\n4\n") }
    end

    context "with a yield in initialize and a block that super passes on" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize
            @a = yield
          end
          def a = @a
          def run = yield
        end
        class Derived < Base
          def initialize = super() { 1 }
          def run = super
        end
        def pick(n) = n < 1 ? Derived.new.run { |a = boom| 1.5 } : 5
        show(Base.new { |a = 4| a }.a)
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
        begin
          Base.new { |a = boom| 1.5 }
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("4\n5\n2\n3\n") }
    end

    context "with a block that a method passes on to the method that yields" do
      let(:program_text) { <<~RUBY }
        def run(n) = n < 1 ? yield : 5
        def pass(n, &block) = run(n, &block)
        def pick(n, other)
          pass(n) do |a = (n + 1), b = begin; boom; ensure; show(6); end|
            1.5
          end
        end
        show(pick(3, -> { 1 }))
        begin
          pick(0, -> { 2 })
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n6\n2\n") }
    end

    context "with a Proc that returns nil beside a Proc that a default value stops" do
      let(:program_text) { <<~RUBY }
        def pick(n)
          stopped = proc { |a = boom| 1.5 }
          stopped.call(1)
          chosen = n < 1 ? stopped : proc { |a = 4| show(a) }
          chosen.call
        end
        pick(3)
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n2\n") }
    end

    context "with an array that gives values to the parameters" do
      let(:program_text) { <<~RUBY }
        def run(n)
          yield([1, 2])
          n < 1 ? yield : 5
        end
        def pick(n)
          run(n) do |a = boom, b = boom|
            show(a + b)
            1.5
          end
        end
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("3\n5\n3\n2\n") }
    end

    context "with a break in the body and a return in a later default value" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def broken(n) = n < 1 ? run { |a = boom| break 1.5 } : 5
        def returned(n)
          run { |a = boom, b = (n < 9 ? (return 1.5) : 3)| 1 } if n < 1
          5
        end
        show(broken(3))
        show(returned(3))
        begin
          broken(0)
        rescue Boom
          show(2)
        end
        begin
          returned(0)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("5\n5\n2\n3\n") }
    end

    context "with a lambda that yields in its default value and calls with and without a value" do
      let(:program_text) { <<~RUBY }
        def pick(n)
          stored = ->(a = yield) { return 1.5 }
          value = n < 1 ? stored.call : 5
          stored.call(1) if 3 < n
          value
        end
        show(pick(3) { boom })
        show(pick(4) { boom })
        begin
          pick(0) { boom }
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n5\n2\n") }
    end

    context "with a yield in the default value and a next in the body of a block that a method passes on" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def pass(&block) = run(&block)
        def fixed = pass { |a = yield| next 1.5 }
        def pick(n) = n < 1 ? fixed { boom } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a block that calls the method around it" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed = run { |a = yield| 1.5 }
        def around(n) = fixed { n < 0 ? boom : around(n - 1) }
        def pick(n) = n < 1 ? around(n) : 5
        show(pick(1))
        begin
          pick(0)
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("5\n9\n") }
    end

    context "with a block that calls the method around it on every path" do
      let(:program_text) { <<~RUBY }
        def run = yield
        def fixed = run { |a = yield| 7 }
        def endless(n) = fixed { endless(n - 1) }
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:31: cannot determine the return type of 'endless'") }
    end
  end
end

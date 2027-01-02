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

    context "with a method that raises on every path but the one that calls itself" do
      let(:program_text) { <<~RUBY }
        def countdown(n) = n < 1 ? boom : countdown(n - 1)
        begin
          countdown(2)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with statements before the call of itself" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          boom if n < 1
          show(n)
          countdown(n - 1)
        end
        begin
          countdown(3)
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("3\n2\n1\n9\n") }
    end

    context "with the value of the call of itself in an expression, an argument and a variable" do
      let(:program_text) { <<~RUBY }
        def sum(n) = n < 1 ? boom : n + sum(n - 1)
        def shown(n) = n < 1 ? boom : show(shown(n - 1))
        def kept(n)
          boom if n < 1
          value = kept(n - 1)
          show(value)
          value
        end
        begin
          show(sum(3))
        rescue Boom
          show(9)
        end
        begin
          shown(3)
        rescue Boom
          show(8)
        end
        begin
          value = kept(3)
          show(value)
        rescue Boom
          show(7)
        end
      RUBY

      it { is_expected.to eq("9\n8\n7\n") }
    end

    context "with a method that also returns a value" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          return 4 if n < 2
          n < 3 ? boom : countdown(n - 2)
        end
        begin
          show(countdown(5))
          show(countdown(4))
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("4\n9\n") }
    end

    context "with three methods that call one another" do
      let(:program_text) { <<~RUBY }
        def first(n) = second(n)
        def second(n)
          show(n)
          third(n)
        end
        def third(n)
          boom if n < 1
          first(n - 1)
        end
        begin
          first(4)
        rescue Boom
          show(9)
        end
        begin
          third(2)
        rescue Boom
          show(8)
        end
      RUBY

      it { is_expected.to eq("4\n3\n2\n1\n0\n9\n1\n0\n8\n") }
    end

    context "with initialize and super" do
      let(:program_text) { <<~RUBY }
        class Chain
          def initialize(n)
            boom if n < 1
            @rest = Chain.new(n - 1)
          end
        end
        class Base
          def walk(n) = n < 1 ? boom : walk(n - 1)
        end
        class Derived < Base
          def walk(n)
            show(n)
            super
          end
        end
        begin
          Chain.new(3)
        rescue Boom
          show(9)
        end
        begin
          Derived.new.walk(2)
        rescue Boom
          show(8)
        end
      RUBY

      it { is_expected.to eq("9\n2\n1\n0\n8\n") }
    end

    context "with a stored lambda that calls itself" do
      let(:program_text) { <<~RUBY }
        countdown = ->(n) { n < 1 ? boom : countdown.call(n - 1) }
        $kept = ->(n) do
          boom if n < 1
          $kept.call(n - 1)
        end
        begin
          countdown.call(3)
        rescue Boom
          show(9)
        end
        begin
          $kept.call(3)
        rescue Boom
          show(8)
        end
      RUBY

      it { is_expected.to eq("9\n8\n") }
    end

    context "with a proc that calls itself or returns from the method" do
      let(:program_text) { <<~RUBY }
        def run
          walk = proc { |n| n < 1 ? (return 3) : walk.call(n - 1) }
          walk.call(5)
          4
        end
        show(run)
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a method that passes its block to itself" do
      let(:program_text) { <<~RUBY }
        def each_down(n, &block)
          boom if n < 1
          yield n
          each_down(n - 1, &block)
        end
        begin
          each_down(3) { |x| show(x) }
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("3\n2\n1\n9\n") }
    end

    context "with a method that calls itself or a block that breaks" do
      let(:program_text) { <<~RUBY }
        def down(n, &block) = n < 1 ? yield(5) : down(n - 1, &block)
        show(down(3) { |x| break x + 1 })
      RUBY

      it { is_expected.to eq("6\n") }
    end

    context "with a block that calls the method around it" do
      let(:program_text) { <<~RUBY }
        def run(n)
          yield(n) if 5 < n
          boom if n < 1
          yield(n)
        end
        def walk(n) = run(n) { |x| walk(x - 1) }
        begin
          walk(7)
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("9\n") }
    end

    context "with an ensure clause that runs on each way out" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          n < 1 ? boom : countdown(n - 1)
        ensure
          show(n)
        end
        def replaced(n)
          n < 1 ? boom : replaced(n - 1)
        ensure
          show(n)
          return 7 if 1 < n
        end
        begin
          countdown(2)
        rescue Boom
          show(9)
        end
        begin
          show(replaced(2))
        rescue Boom
          show(8)
        end
      RUBY

      it { is_expected.to eq("0\n1\n2\n9\n0\n1\n2\n7\n") }
    end

    context "with a rescue clause that gives a value or raises outside" do
      let(:program_text) { <<~RUBY }
        def rescued(n)
          n < 1 ? boom : rescued(n - 1)
        rescue Boom
          5
        end
        def replaced(n)
          begin
            boom if n < 1
          rescue Boom
            show(n)
          end
          bang if n < 1
          replaced(n - 1)
        end
        show(rescued(3))
        begin
          replaced(2)
        rescue Bang
          show(9)
        end
      RUBY

      it { is_expected.to eq("5\n0\n9\n") }
    end

    context "with a loop that raises before the call of itself" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          while n < 9
            boom if 6 < n
            n = n + 1
          end
          countdown(n)
        end
        begin
          countdown(2)
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("9\n") }
    end

    context "with a safe navigation of a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        class Counter
          def down(n) = n < 1 ? boom : down(n - 1)
        end
        def counter(n) = n < 1 ? nil : Counter.new
        begin
          counter(1)&.down(3)
        rescue Boom
          show(9)
        end
        counter(0)&.down(3)
        show(8)
      RUBY

      it { is_expected.to eq("9\n8\n") }
    end

    context "with a method whose copy for one type of receiver never returns" do
      let(:program_text) { <<~RUBY }
        class Giver
          def go(n) = 5
        end
        class Raiser
          def go(n) = n < 1 ? boom : ask(self, n - 1)
        end
        def ask(target, n) = target.go(n)
        show(ask(Giver.new, 3))
        begin
          ask(Raiser.new, 3)
        rescue Boom
          show(9)
        end
      RUBY

      it { is_expected.to eq("5\n9\n") }
    end

    context "with two exceptions that different paths raise" do
      let(:program_text) { <<~RUBY }
        def countdown(n)
          boom if 0 < n && n < 2
          bang if n < 1
          countdown(n - 2)
        end
        begin
          countdown(5)
        rescue Boom
          show(1)
        end
        begin
          countdown(4)
        rescue Bang
          show(2)
        end
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a method that calls itself on every path" do
      let(:program_text) { <<~RUBY }
        def endless(n) = n < 1 ? endless(1) : endless(n - 1)
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:28: cannot determine the return type of 'endless'") }
    end

    context "with methods that call one another on every path" do
      let(:program_text) { <<~RUBY }
        def one(n) = two(n)
        def two(n) = n < 1 ? one(1) : one(n - 1)
        one(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:29: cannot determine the return type of 'one'") }
    end

    context "with a method that raises after a call of itself" do
      let(:program_text) { <<~RUBY }
        def endless(n)
          endless(n - 1)
          boom if n < 1
          endless(n)
        end
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:32: cannot determine the return type of 'endless'") }
    end

    context "with a method that rescues its exception and calls itself" do
      let(:program_text) { <<~RUBY }
        def endless(n)
          boom if n < 1
          endless(n - 1)
        rescue Boom
          endless(3)
        end
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:33: cannot determine the return type of 'endless'") }
    end

    context "with a block that calls the method around it before an exception" do
      let(:program_text) { <<~RUBY }
        def run(n)
          yield(n)
          boom if n < 1
          yield(n)
        end
        def endless(n) = run(n) { |x| endless(x - 1) }
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:33: cannot determine the return type of 'endless'") }
    end
  end
end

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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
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
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def give = yield
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with a default value that returns from a lambda in a method that goes on" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = (return 5 if k < 2; 3)| a + 1 }
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n") }
    end

    context "with a keyword parameter" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a: (return 5 if k < 2; 3)| a + 1 }
          show(adder.call)
          show(adder.call(a: 7))
          6
        end
        show(run(1))
      RUBY

      it { is_expected.to eq("5\n8\n6\n") }
    end

    context "with a second default value that returns the first parameter" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = (return 5 if k < 2; 3), b: (return a + 1 if k < 3; 4)| a + b }
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
        show(run(3))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n7\n6\n") }
    end

    context "with a return in the default value and in the body" do
      let(:program_text) { <<~RUBY }
        def run(k)
          reader = lambda do |a = (return 5 if k < 2; 3)|
            return a if k < 3
            8
          end
          show(reader.call)
          6
        end
        show(run(1))
        show(run(2))
        show(run(3))
      RUBY

      it { is_expected.to eq("5\n6\n3\n6\n8\n6\n") }
    end

    context "with a return without a value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          reader = lambda { |a = (return if k < 2; 3)| a }
          show(reader.call || 7)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("7\n6\n3\n6\n") }
    end

    context "with a return of an object in a method that returns an Integer" do
      let(:program_text) { <<~RUBY }
        class Box
          def initialize(value)
            @value = value
          end
          def value = @value
        end
        def run(k)
          maker = lambda { |a = (return Box.new(5) if k < 2; 3)| Box.new(a + 1) }
          show(maker.call.value)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n") }
    end

    context "with an ensure clause in the default value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = begin; return 5 if k < 2; 3; ensure; show(8); end| a + 1 }
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("8\n5\n6\n8\n4\n6\n") }
    end

    context "with an ensure clause around the call of the lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = (return 5 if k < 2; 3)| a + 1 }
          begin
            show(adder.call)
          ensure
            show(9)
          end
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n9\n6\n4\n9\n6\n") }
    end

    context "with a default value that returns or raises" do
      let(:program_text) { <<~RUBY }
        def run(k)
          raiser = lambda { |a = (return 5 if k < 2; boom)| a + 1 }
          begin
            show(raiser.call)
          rescue Boom
            show(9)
          end
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n9\n6\n") }
    end

    context "with a loop in the default value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          counter = lambda { |a = (i = 0; while i < 3; i = i + 1; return i + 10 if i == k; show(i); end; i)| a + 1 }
          show(counter.call)
          6
        end
        show(run(2))
        show(run(5))
      RUBY

      it { is_expected.to eq("1\n12\n6\n1\n2\n3\n4\n6\n") }
    end

    context "with a lambda in the default value of a lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda do |a = (inner = lambda { |b = (return 5 if k < 2; 3)| b + 10 }; return 7 if k == 3; inner.call)|
            a + 1
          end
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
        show(run(3))
      RUBY

      it { is_expected.to eq("6\n6\n14\n6\n7\n6\n") }
    end

    context "with a block in the default value that returns from the lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = give { return 5 if k < 2; 3 }| a + 1 }
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n") }
    end

    context "with a proc in the body whose default value returns from the lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda do
            inner = proc { |a = (return 5 if k < 2; 3)| a + 10 }
            inner.call + 1
          end
          show(adder.call)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n14\n6\n") }
    end

    context "with a lambda that runs after its method ends" do
      let(:program_text) { <<~RUBY }
        def make(k) = lambda { |a = (return 5 if k < 2; 3)| a + 1 }
        show(make(1).call)
        show(make(2).call)
        show(make(1).call(8))
      RUBY

      it { is_expected.to eq("5\n4\n9\n") }
    end

    context "with a lambda that a method yields to" do
      let(:program_text) { <<~RUBY }
        def run(k)
          adder = lambda { |a = (return 5 if k < 2; 3)| a + 1 }
          show(give(&adder))
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n") }
    end

    context "with a default value that calls the method around the lambda again" do
      let(:program_text) { <<~RUBY }
        def run(k)
          return 4 if k == 0
          adder = lambda { |a = (return run(k - 1) + 5 if k < 2; run(k - 1))| a + 2 }
          show(adder.call)
          k
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("9\n3\n4\n3\n") }
    end

    context "with a lambda in a method that two classes inherit" do
      let(:program_text) { <<~RUBY }
        class Base
          def run(k)
            adder = lambda { |a = (return number if k < 2; 3)| a + 1 }
            show(adder.call)
            6
          end
        end
        class One < Base
          def number = 11
        end
        class Two < Base
          def number = 12
        end
        show(One.new.run(1))
        show(Two.new.run(1))
        show(Two.new.run(2))
      RUBY

      it { is_expected.to eq("11\n6\n12\n6\n4\n6\n") }
    end

    context "with a lambda that a loop makes" do
      let(:program_text) { <<~RUBY }
        def run(k)
          i = 0
          while i < 3
            i = i + 1
            adder = lambda { |a = (return i + 10 if i < k; 3)| a + i }
            show(adder.call)
          end
          6
        end
        show(run(2))
      RUBY

      it { is_expected.to eq("11\n5\n6\n6\n") }
    end

    context "with a lambda at the top level" do
      let(:program_text) { <<~RUBY }
        k = 1
        adder = lambda { |a = (return 5 if k < 2; 3)| a + 1 }
        show(adder.call)
        k = 2
        show(adder.call)
      RUBY

      it { is_expected.to eq("5\n4\n") }
    end

    context "with a super that calls lambda" do
      let(:program_text) { <<~RUBY }
        class Tool
          def lambda(k)
            adder = super() { |a = (return 5 if k < 2; 3)| a + 1 }
            show(adder.call)
            6
          end
        end
        show(Tool.new.lambda(1))
        show(Tool.new.lambda(2))
      RUBY

      it { is_expected.to eq("5\n6\n4\n6\n") }
    end

    context "with a method named lambda that the program defines" do
      let(:program_text) { <<~RUBY }
        class Tool
          def lambda = yield
          def run(k)
            show(lambda { |a = (return 5 if k < 2; 3)| a + 1 })
            6
          end
        end
        show(Tool.new.run(1))
        show(Tool.new.run(2))
      RUBY

      it { is_expected.to eq("5\n4\n6\n") }
    end
  end
end

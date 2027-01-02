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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ArgumentError < StandardError
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with lambdas of different numbers of parameters in a local variable" do
      let(:program_text) { <<~RUBY }
        def run(c)
          f = c ? ->(x) { x } : ->(x, y = 1) { x + y }
          f.call(3)
        end
        show(run(true))
        show(run(false))
      RUBY

      it { is_expected.to eq("3\n4\n") }
    end

    context "with instances that keep blocks made from the names of methods" do
      let(:program_text) { <<~RUBY }
        class Number
          attr_reader :value

          def initialize(value)
            @value = value
          end

          def succ = value + 1
          def add(other) = value + other.value
        end
        class Keep
          def initialize(&block)
            @block = block
          end

          def one(x)
            @block.call(x)
          rescue ArgumentError
            -1
          end

          def two(x, y)
            @block.call(x, y)
          rescue ArgumentError
            -2
          end
        end
        def try(keep)
          show(keep.one(Number.new(4)))
          show(keep.two(Number.new(4), Number.new(5)))
        end
        try(Keep.new(&:succ))
        try(Keep.new(&:add))
      RUBY

      it { is_expected.to eq("5\n-2\n-1\n9\n") }
    end

    context "with lambdas that take different keywords in a global variable" do
      let(:program_text) { <<~RUBY }
        def try
          $f.call(1, k: 10)
        rescue ArgumentError
          -1
        end
        $f = ->(x, k: 1) { x + k }
        show(try)
        $f = ->(x, j:, k: 4) { x + j + k }
        show(try)
        show($f.call(1, j: 20))
        $f = ->(x) { x }
        show(try)
      RUBY

      it { is_expected.to eq("11\n-1\n25\n-1\n") }
    end

    context "with lambdas and a proc in the elements of an array" do
      let(:program_text) { <<~RUBY }
        def none(f)
          f.call
        rescue ArgumentError
          -1
        end
        def two(f)
          f.call(3, 4)
        rescue ArgumentError
          -1
        end
        FS = [-> { 7 }, ->(x, y) { x + y }, proc { |x| x ? x : 9 }]
        i = 0
        while i < 3
          show(none(FS[i]))
          show(two(FS[i]))
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("7\n-1\n-1\n7\n9\n3\n") }
    end

    context "with a yield to procs that take one or two elements of an array" do
      let(:program_text) { <<~RUBY }
        def give = yield([3, 4])
        def run(c)
          f = c ? proc { |x| x[1] } : proc { |x, y| x + y }
          give(&f)
        end
        show(run(true))
        show(run(false))
      RUBY

      it { is_expected.to eq("4\n7\n") }
    end

    context "with lambdas that return values of types without a common type" do
      let(:program_text) { <<~RUBY }
        def try(f)
          show(f.call(1))
        rescue ArgumentError
          show(f.call("a", "b"))
        end
        def pick(c) = c ? ->(x) { x } : ->(x, y) { y }
        try(pick(true))
        try(pick(false))
      RUBY

      it { is_expected.to eq("1\nb\n") }
    end

    context "with lambdas that take a block and nil in one variable" do
      let(:program_text) { <<~RUBY }
        def run(n)
          f = nil
          f = ->(x, &b) { b ? b.call(x) : x } if n < 2
          f = ->(x, y = 3, &b) { b ? b.call(x, y) : x + y } if n < 1
          f ? f.call(1) + f.call(1) { |v, w| w ? v + w : 50 } : 0
        end
        show(run(0))
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("8\n51\n0\n") }
    end

    context "with a call that none of the lambdas accepts" do
      let(:program_text) { <<~RUBY }
        def run(c)
          f = c ? ->(x) { x } : ->(x, y) { x + y }
          f.call(1, 2, 3)
        end
        run(true)
      RUBY
      let(:message) { /wrong number of arguments \(given 3, expected 1\)/ }

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, message) }
    end
  end
end

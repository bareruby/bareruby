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
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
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
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class String
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Box
        attr_reader :value
        def initialize(value) = @value = value
      end
      class Pair
        attr_reader :box
        def initialize(value) = @box = Box.new(value)
      end
      # Calls of a method that names its block are not expanded, and those of a method that only yields are.
      def seven(n, &b)
        b.call(n)
        3
      ensure
        return 7
      end
      def expanded_seven(n)
        yield(n)
        3
      ensure
        return 7
      end
      def pass(n, &b) = b.call(n)
      # Every block of the program goes through this one method.
      def countdown(n)
        yield(n)
        countdown(n - 1) { |x| yield(x) } if 0 < n
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with break without a value" do
      let(:program_text) { <<~RUBY }
        seven(1) { |x| break }
        show(seven(2) { |x| break })
        show(seven(3) { |x| break if x == 4 })
      RUBY

      it { is_expected.to eq("7\n7\n") }
    end

    context "with values of break in another type than the value of the method" do
      let(:program_text) { <<~RUBY }
        show(seven(1) { |x| break nil })
        show(seven(2) { |x| break "k" })
        show(seven(3) { |x| break Box.new(x) })
        show(seven(4) { |x| break proc { |y| y } })
        show(seven(5) { |x| break 5 })
      RUBY

      it { is_expected.to eq("7\n7\n7\n7\n7\n") }
    end

    context "with break in a block of a call that is expanded" do
      let(:program_text) { <<~RUBY }
        expanded_seven(1) { |x| break }
        show(expanded_seven(2) { |x| break "k" })
        show(expanded_seven(3) { |x| break Box.new(x) if x == 3; 4 })
      RUBY

      it { is_expected.to eq("7\n7\n") }
    end

    context "with a value of break that has an effect" do
      let(:program_text) { <<~RUBY }
        show(seven(1) { |x| break (show(x); "k") })
        show(expanded_seven(2) { |x| break (show(x); Box.new(show(3))) })
      RUBY

      it { is_expected.to eq("1\n7\n2\n3\n7\n") }
    end

    context "with return in a block" do
      let(:program_text) { <<~RUBY }
        def text(n)
          seven(n) { |x| return "k" if x == 1; 2 }
          show(n)
          9
        end
        def nothing(n)
          show(expanded_seven(n) { |x| return })
          5
        end
        show(text(1))
        show(nothing(2))
      RUBY

      it { is_expected.to eq("1\n9\n7\n5\n") }
    end

    context "with return in the body of the ensure clause" do
      let(:program_text) { <<~RUBY }
        def nothing
          return nil
        ensure
          return 5
        end
        def text(n)
          return "k" if n == 1
          return Box.new(show(n))
        ensure
          return n + 5
        end
        show(nothing)
        show(text(1))
        show(text(2))
      RUBY

      it { is_expected.to eq("5\n6\n2\n7\n") }
    end

    context "with an ensure clause that ends the jump in only one of its ways" do
      let(:program_text) { <<~RUBY }
        def some(n, &b)
          b.call(n)
          3
        ensure
          return 7 if n == 1
        end
        show(some(1) { |x| break 5 })
        show(some(2) { |x| break 5 })
        def either(n, &b)
          b.call(n)
          3
        ensure
          if n == 1
            return 7
          else
            return 8
          end
        end
        show(either(1) { |x| break "k" })
        show(either(2) { |x| break "k" })
      RUBY

      it { is_expected.to eq("7\n5\n7\n8\n") }
    end

    context "with nested ensure clauses" do
      let(:program_text) { <<~RUBY }
        def outer_ends(n, &b)
          begin
            b.call(n)
          ensure
            show(1)
          end
          3
        ensure
          return 7
        end
        def inner_ends(n, &b)
          begin
            b.call(n)
          ensure
            return 8
          end
        ensure
          show(2)
        end
        show(outer_ends(3) { |x| break "k" })
        show(inner_ends(3) { |x| break "k" })
      RUBY

      it { is_expected.to eq("1\n7\n2\n8\n") }
    end

    context "with break and next of ensure clauses in a loop" do
      let(:program_text) { <<~RUBY }
        def m
          n = 0
          while n < 3
            n = n + 1
            begin
              pass(n) { |x| return "k" }
            ensure
              next if n == 1
              break
            end
          end
          show(n)
          value = while true
            begin
              break "k"
            ensure
              break 4
            end
          end
          show(value)
          5
        end
        show(m)
      RUBY

      it { is_expected.to eq("2\n4\n5\n") }
    end

    context "with next of a block that the ensure clause of the block ends" do
      let(:program_text) { <<~RUBY }
        block = proc do |x|
          next "k" if x == 1
          next
        ensure
          next x + 5
        end
        show(block.call(1))
        show(block.call(2))
        show(expanded_seven(1) { |x| begin; next "k"; ensure; next 4; end })
      RUBY

      it { is_expected.to eq("6\n7\n7\n") }
    end

    context "with return in lambda" do
      let(:program_text) { <<~RUBY }
        l = lambda do |x|
          seven(x) { |y| return "k" }
          return nil if x == 1
          return Box.new(x)
        ensure
          return x + 1
        end
        show(l.call(1))
        show(l.call(2))
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with a block that goes through another method on the way to the ensure clause" do
      let(:program_text) { <<~RUBY }
        def through(n, &b)
          pass(n, &b)
          3
        ensure
          return 7
        end
        def m(n)
          show(through(n) { |x| return "k" })
          pass(n) { |x| return 5 if x == 1; 3 }
          9
        end
        show(m(1))
        show(m(2))
      RUBY

      it { is_expected.to eq("7\n5\n7\n9\n") }
    end

    context "with a method that only one of the calls leaves through an ensure clause that ends the jump" do
      let(:program_text) { <<~RUBY }
        def m(n)
          countdown(n) { |x| return 5 if x == 3; 3 }
          begin
            countdown(n) { |x| return "k" if x == 1; 3 }
          ensure
            return 7
          end
        end
        show(m(1))
        show(m(3))
      RUBY

      it { is_expected.to eq("7\n5\n") }
    end

    context "with a block in another block that goes through the same methods" do
      let(:program_text) { <<~RUBY }
        def through(n, &b)
          countdown(n, &b)
          3
        ensure
          return 7
        end
        def m
          through(1) do |x|
            show(x)
            through(1) { |y| return nil if y == 1; 5 }
          end
          9
        end
        show(m)
      RUBY

      it { is_expected.to eq("1\n0\n9\n") }
    end

    context "with an object of an earlier jump to the same target" do
      let(:program_text) { <<~RUBY }
        def find(n)
          countdown(n) { |x| return Pair.new(x + 10) if x == 3; 3 }
          begin
            countdown(n) { |x| return "k" if x == 1; 3 }
          ensure
            return Pair.new(7)
          end
        end
        def outer(n) = find(n).box.value
        def fill(n)
          pairs = [Pair.new(n), Pair.new(n + 1), Pair.new(n + 2)]
          n == 0 ? pairs[1].box.value : fill(n - 1)
        end
        show(outer(5))
        show(fill(6))
        show(outer(2))
        show(outer(5))
      RUBY

      it { is_expected.to eq("13\n1\n7\n13\n") }
    end
  end
end

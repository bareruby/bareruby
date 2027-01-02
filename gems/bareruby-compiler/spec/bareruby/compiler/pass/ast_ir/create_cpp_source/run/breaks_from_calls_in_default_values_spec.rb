# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    # A read of an object that has ended often gives the right output, so the program checks its own memory.
    subject(:output) { program_output({ **files, "native.cpp" => native_text }, "-fsanitize=address") }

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
        Primitive.native_def :show_text, function: :show_text, returns: nil, parameters: { text: String }
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
        def initialize = nil
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Label
        attr_accessor :text
        def initialize(text) = @text = text
      end
      # Calls of a method that names its block are not expanded.
      def give(n, &block)
        yield n
        show(99)
        n
      end
      def label(n, &block)
        yield n
        Label.new("none")
      end
      def down(n)
        yield n
        down(n - 1) { |x| yield x } if 0 < n
        n
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      extern "C" const char* __asan_default_options() { return "detect_stack_use_after_return=1"; }
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a lambda whose default value has a break without a value" do
      let(:program_text) { <<~RUBY }
        ->(a = give(1) { break }) { show(a ? 1 : 2) }.call
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a block whose keyword has a default value with a break" do
      let(:program_text) { <<~RUBY }
        give(2) { |a, b: give(1) { |x| break x + 3 }| show(b) }
      RUBY

      it { is_expected.to eq("4\n99\n") }
    end

    context "with a block that a variable keeps" do
      let(:program_text) { <<~RUBY }
        def run(k)
          block = proc { |a, b = give(a) { |x| break x + 3 if x < 2 }| b + 10 }
          show(block.call(k))
          show(block.call(k, 7))
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("14\n17\n99\n12\n17\n") }
    end

    context "with a method whose default value calls a method that yields in its own block" do
      let(:program_text) { <<~RUBY }
        def run(a = down(1) { |x| break x + 4 if x < 1 }) = show(a)
        run
        run(3)
      RUBY

      it { is_expected.to eq("4\n3\n") }
    end

    context "with a lambda in the default value of a block" do
      let(:program_text) { <<~RUBY }
        give(2) { |a, b: ->(c = give(a) { |x| break x + 2 }) { c + 10 }.call| show(b) }
      RUBY

      it { is_expected.to eq("14\n99\n") }
    end

    context "with default values that read each other" do
      let(:program_text) { <<~RUBY }
        run = ->(a, b = give(a) { |x| break x + 1 }, c: give(b) { |x| break x + a }) { show(a + b + c) }
        run.call(1)
        run.call(1, 5)
        run.call(1, 5, c: 3)
      RUBY

      it { is_expected.to eq("6\n12\n9\n") }
    end

    context "with an object that the break returns" do
      let(:program_text) { <<~'RUBY' }
        def run(n) = ->(a = label(n) { |x| break Label.new("text #{x}") }) { a }.call
        first = run(1)
        second = run(2)
        show_text(first.text)
        show_text(second.text)
      RUBY

      it { is_expected.to eq("text 1\ntext 2\n") }
    end

    context "with a block in the body of a class" do
      let(:program_text) { <<~RUBY }
        class Label
          give(2) { |a, b = give(a) { |x| break x + 3 }| show(b) }
        end
      RUBY

      it { is_expected.to eq("5\n99\n") }
    end

    context "with a default value whose break leaves an ensure clause" do
      let(:program_text) { <<~RUBY }
        ->(a = begin; give(1) { |x| break x + 3 }; ensure; show(8); end) { show(a) }.call
      RUBY

      it { is_expected.to eq("8\n4\n") }
    end

    context "with a call that has ended before the break" do
      let(:program_text) { <<~RUBY }
        def keep(n, &block)
          $kept = block
          yield if n < 2
          n
        end
        run = ->(n, a = keep(n) { break 5 }) { show(a) }
        run.call(1)
        run.call(2)
        begin
          $kept.call
        rescue LocalJumpError
          show(4)
        end
      RUBY

      it { is_expected.to eq("5\n2\n4\n") }
    end

    context "with a lambda that runs again before the break" do
      let(:program_text) { <<~RUBY }
        def again(n, run, last)
          if 0 < n
            run.call(n - 1, ->(x) { yield x })
          else
            last.call(5)
          end
          n + 50
        end
        def start
          run = nil
          run = ->(n, last, a = again(n, run, last) { |x| break x }) { show(n); show(a); a }
          run.call(1, ->(x) { x })
        end
        show(start)
      RUBY

      it { is_expected.to eq("1\n5\n5\n") }
    end

    context "with a block whose default value calls a method that yields in its own block" do
      let(:program_text) { <<~RUBY }
        give(1) { |a, b = down(a) { |x| break x + 4 if x < 1 }| show(b) }
      RUBY

      it { is_expected.to eq("4\n99\n") }
    end

    context "with a call in the default value that is expanded" do
      let(:program_text) { <<~RUBY }
        def once(n)
          yield n
          n
        end
        give(2) { |a, b: once(a) { |x| break x + 3 }| show(b) }
      RUBY

      it { is_expected.to eq("5\n99\n") }
    end

    context "with a proc in the default value of a method" do
      let(:program_text) { <<~RUBY }
        def run(a = proc { give(1) { |x| break x + 3 } }.call) = show(a)
        run
        run(2)
      RUBY

      it { is_expected.to eq("4\n2\n") }
    end
  end
end

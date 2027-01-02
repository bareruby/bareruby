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
        def raise(...) = Primitive.raise_exception(...)
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class NilClass
        def nil? = true
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
        attr_reader :message
        def initialize(message = nil) = @message = message
      end
      class StandardError < Exception
      end
      class ArgumentError < StandardError
      end
      class RuntimeError < StandardError
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class TypeError < StandardError
      end
      class LocalJumpError < StandardError
      end
      class Node
        attr_accessor :value, :rest
        def initialize(value, rest = nil)
          @value = value
          @rest = rest
        end
      end
      def show_list(node)
        while node
          show(node.value)
          node = node.rest
        end
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      #if __has_include("string.hpp")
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
      #endif
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a loop that keeps the object of the last yield during the next one" do
      let(:program_text) { <<~RUBY }
        def each_pair(&block)
          i = 0
          last = nil
          while i < 4
            node = yield i
            show(last.value) if last
            last = node
            i += 1
          end
          last
        end
        show(each_pair { |x| Node.new(x) }.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a block that returns a list of any length" do
      let(:program_text) { <<~RUBY }
        def give(&block) = yield 4
        list = give do |n|
          made = nil
          while 0 < n
            made = Node.new(n, made)
            n -= 1
          end
          made
        end
        show_list(list)
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end

    context "with a lambda that returns an object of its caller where another one returns a list" do
      let(:program_text) { <<~RUBY }
        def count_down(n)
          n < 1 ? nil : Node.new(n, count_down(n - 1))
        end
        def show_each(holder)
          holder.rest = count_down(1)
          i = 0
          while i < 3
            action = i == 0 ? ->(n) { count_down(n) } : ->(n) { n == 4 ? nil : holder }
            show_list(action.call(i + 2))
            i += 1
          end
        end
        show_each(Node.new(9))
      RUBY

      it { is_expected.to eq("2\n1\n9\n1\n") }
    end

    context "with a lambda that returns the list of a recursive method" do
      let(:program_text) { <<~RUBY }
        def count_down(n)
          return nil if n == 0
          Node.new(n, count_down(n - 1))
        end
        def call_twice(make)
          list = make.call(3)
          make.call(5)
          list
        end
        show_list(call_twice(->(n) { count_down(n) }))
      RUBY

      it { is_expected.to eq("3\n2\n1\n") }
    end

    context "with yields that give the strings that a block makes" do
      let(:program_text) { <<~'RUBY' }
        def collect(&block)
          first = yield 1
          second = yield 2
          show(first)
          show(second)
          first
        end
        show(collect { |n| "n#{n}" })
      RUBY

      it { is_expected.to eq("n1\nn2\nn1\n") }
    end

    context "with a loop that keeps the string of the last yield during the next one" do
      let(:program_text) { <<~'RUBY' }
        def collect(&block)
          i = 0
          last = nil
          while i < 4
            text = yield i
            show(last) if last
            last = text
            i += 1
          end
          last
        end
        show(collect { |n| "n#{n}" } || "none")
      RUBY

      it { is_expected.to eq("n0\nn1\nn2\nn3\n") }
    end

    context "with a block that adds objects to a list in a variable of the method around it" do
      let(:program_text) { <<~RUBY }
        def three_times(&block)
          yield 1
          yield 2
          yield 3
          nil
        end
        def build
          list = nil
          three_times { |n| list = Node.new(n, list) }
          list
        end
        first = build
        build
        show_list(first)
      RUBY

      it { is_expected.to eq("3\n2\n1\n") }
    end

    context "with a block that adds text to a string in a variable of the method around it" do
      let(:program_text) { <<~'RUBY' }
        def twice(&block)
          yield 1
          yield 2
          nil
        end
        def join(start)
          text = start
          twice { |n| text = "#{text}#{n}" }
          text
        end
        first = join("a")
        second = join("b")
        show(first)
        show(second)
      RUBY

      it { is_expected.to eq("a12\nb12\n") }
    end

    context "with a returned lambda whose variable refers to a list" do
      let(:program_text) { <<~RUBY }
        def keep(n)
          list = nil
          while 0 < n
            list = Node.new(n, list)
            n -= 1
          end
          -> { list }
        end
        first = keep(3)
        keep(5)
        show_list(first.call)
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a block that raises after it added an object to a list" do
      let(:program_text) { <<~RUBY }
        def each_number(holder, &block)
          i = 0
          while i < 5
            yield holder, i
            i += 1
          end
        end
        holder = Node.new(9)
        begin
          each_number(holder) do |node, i|
            node.rest = Node.new(i, node.rest)
            raise("x") if i == 2
          end
        rescue RuntimeError
          show(5)
        end
        show_list(holder)
      RUBY

      it { is_expected.to eq("5\n9\n2\n1\n0\n") }
    end

    context "with a return in a block that gives a list of any length" do
      let(:program_text) { <<~RUBY }
        def each_pair(&block)
          yield 2
          yield 3
        end
        def list_of(size)
          each_pair do |n|
            list = nil
            i = 0
            while i < n
              list = Node.new(i, list)
              i += 1
            end
            return list if n == size
          end
          nil
        end
        first = list_of(2)
        second = list_of(3)
        show_list(first)
        show_list(second)
      RUBY

      it { is_expected.to eq("1\n0\n2\n1\n0\n") }
    end

    context "with a break in a block that gives a list of any length" do
      let(:program_text) { <<~RUBY }
        def each_pair(&block)
          yield 2
          yield 3
          nil
        end
        def count_down(n)
          n < 1 ? nil : Node.new(n, count_down(n - 1))
        end
        first = each_pair { |n| break count_down(n) if n == 2 }
        second = each_pair { |n| break count_down(n) if n == 3 }
        show_list(first)
        show_list(second)
      RUBY

      it { is_expected.to eq("2\n1\n3\n2\n1\n") }
    end

    context "with a return in a block that takes a string through an ensure clause" do
      let(:program_text) { <<~'RUBY' }
        def each_pair(&block)
          yield 1
          yield 2
        ensure
          show(0)
        end
        def name_of(number)
          each_pair { |n| return "n#{n}" if n == number }
          "none"
        end
        first = name_of(1)
        second = name_of(2)
        show(first)
        show(second)
      RUBY

      it { is_expected.to eq("0\n0\nn1\nn2\n") }
    end
  end
end

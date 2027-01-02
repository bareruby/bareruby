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
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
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
      class IndexError < StandardError
      end
      class RangeError < StandardError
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
      class Button
        attr_accessor :id, :action, :below
        def initialize(id, below = nil)
          @id = id
          @below = below
        end
      end
      def show_actions(button)
        while button
          action = button.action
          show(action.call(1)) if action
          button = button.below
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

    context "with a method that returns a lambda in each of its recursive calls" do
      let(:program_text) { <<~RUBY }
        def adder(n)
          return ->(x) { x } if n == 0
          inner = adder(n - 1)
          ->(x) { inner.call(x) + n }
        end
        first = adder(3)
        second = adder(2)
        show(first.call(1))
        show(second.call(1))
      RUBY

      it { is_expected.to eq("7\n4\n") }
    end

    context "with a recursive method that stores a lambda in each object that it returns" do
      let(:program_text) { <<~RUBY }
        def buttons(n)
          return nil if n == 0
          button = Button.new(n)
          button.action = ->(x) { x + n }
          button.below = buttons(n - 1)
          button
        end
        top = buttons(4)
        buttons(2)
        show_actions(top)
      RUBY

      it { is_expected.to eq("5\n4\n3\n2\n") }
    end

    context "with a lambda inside a lambda that uses the variables of both" do
      let(:program_text) { <<~RUBY }
        def buttons(n)
          return nil if n == 0
          button = Button.new(n)
          give = ->(y) { ->(x) { x + y + n } }
          button.action = give.call(5)
          button.below = buttons(n - 1)
          button
        end
        top = buttons(3)
        buttons(2)
        show_actions(top)
      RUBY

      it { is_expected.to eq("9\n8\n7\n") }
    end

    context "with a recursive method that wraps its block in another block" do
      let(:program_text) { <<~RUBY }
        def wrap(n, &block)
          return block if n == 0
          node = Node.new(n)
          wrap(n - 1) do |x|
            node.value += x
            block.call(node.value)
          end
        end
        chain = wrap(3) { |x| x }
        show(chain.call(1))
        show(chain.call(1))
      RUBY

      it { is_expected.to eq("7\n14\n") }
    end

    context "with a closure that no moved object leads to" do
      let(:program_text) { <<~RUBY }
        def count_down(n)
          return nil if n == 0
          Node.new(n, count_down(n - 1))
        end
        def twice(&block)
          yield 1
          yield 2
          nil
        end
        list = count_down(2)
        sum = 0
        twice { |n| sum += n }
        show(sum)
        show_list(list)
      RUBY

      it { expect(files.fetch("main.cpp")).to include("struct Environment_2 {\n  int32_t sum_11{};\n};\n") }
      it { expect(files.fetch("moving.hpp")).not_to include("Proc") }
    end

    context "with an expanded block that puts a lambda into each element of an array" do
      let(:program_text) { <<~RUBY }
        def count_up(n)
          i = 0
          while i < n
            yield i
            i += 1
          end
          nil
        end
        actions = [nil, nil, nil]
        count_up(3) { |i| actions[i] = -> { i + 4 } }
        i = 0
        while i < 3
          action = actions[i]
          show(action.call) if action
          i += 1
        end
      RUBY

      it { is_expected.to eq("4\n5\n6\n") }
    end

    context "with a method that stores a lambda whose variable refers to a list of its caller" do
      let(:program_text) { <<~RUBY }
        def set(button, list)
          button.action = -> { list }
          nil
        end
        def fill(button, n)
          list = nil
          while 0 < n
            list = Node.new(n, list)
            n -= 1
          end
          set(button, list)
          nil
        end
        first = Button.new(1)
        second = Button.new(2)
        fill(first, 3)
        fill(second, 5)
        action = first.action
        show_list(action.call) if action
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a method that raises after it stored a lambda" do
      let(:program_text) { <<~RUBY }
        $top = nil
        def add(n)
          return nil if n == 0
          add(n - 1)
          node = Node.new(n)
          button = Button.new(n, $top)
          button.action = ->(x) { node.value + x }
          $top = button
          raise("x") if n == 3
          nil
        end
        begin
          add(3)
        rescue RuntimeError
          show(0)
        end
        show_actions($top)
      RUBY

      it { is_expected.to eq("0\n4\n3\n2\n") }
    end

    context "with an exception that keeps a lambda" do
      let(:program_text) { <<~RUBY }
        class ActionError < StandardError
          attr_accessor :action
        end
        def fail_with(n)
          error = ActionError.new
          error.action = ->(x) { x + n }
          raise(error)
        end
        i = 0
        while i < 3
          begin
            fail_with(i)
          rescue ActionError => e
            action = e.action
            show(action.call(1)) if action
          end
          i += 1
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with lambdas in a list that each replace the object of their own variable" do
      let(:program_text) { <<~RUBY }
        def cell(value)
          node = Node.new(value)
          ->(other) {
            old = node.value
            node = Node.new(other)
            old
          }
        end
        top = nil
        i = 1
        while i < 5
          button = Button.new(i, top)
          button.action = cell(i)
          top = button
          i += 1
        end
        button = top
        while button
          action = button.action
          id = button.id
          action.call(id + 4) if action && id
          button = button.below
        end
        show_actions(top)
      RUBY

      it { is_expected.to eq("8\n7\n6\n5\n") }
    end

    context "with blocks whose methods have ended before the program calls their returns" do
      let(:program_text) { <<~RUBY }
        def keep(&block) = block
        def buttons(n)
          button = Button.new(n)
          block = keep { |x| return button if x == n; x }
          button.action = block
          return button if n == 1
          button.below = buttons(n - 1)
          show(block.call(9))
          button
        end
        button = buttons(3)
        while button
          begin
            action = button.action
            action.call(button.id) if action
          rescue LocalJumpError
            show(button.id)
          end
          button = button.below
        end
      RUBY

      it { is_expected.to eq("9\n9\n3\n2\n1\n") }
    end
  end
end

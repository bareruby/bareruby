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
        Primitive.native_def :show_text, function: :show_text, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class Bool
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Node
        attr_accessor :value
        def initialize(value) = @value = value
      end
      def held(&block) = block.call
      def give(number, &block) = block.call(number)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String text;
        text = {digits + value, 1};
        return &text;
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a block of a method that reads the parameter before it in a default value of a lambda" do
      let(:program_text) { <<~RUBY }
        f = lambda { |a, b = held { a + 1 }| show(b) }
        f.call(3)
        f.call(3, 8)
      RUBY

      it { is_expected.to eq("4\n8\n") }
    end

    context "with a proc that reads the parameter before it in a default value of a block" do
      let(:program_text) { <<~RUBY }
        pr = proc { |c, d = proc { c }.call| show(d) }
        pr.call(7)
      RUBY

      it { is_expected.to eq("7\n") }
    end

    context "with a lambda that reads two parameters in the default value of a keyword of a block" do
      let(:program_text) { <<~RUBY }
        pr = proc { |a, b, c: -> { a + b }.call| show(c) }
        pr.call(1, 2)
        pr.call(1, 2, c: 9)
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end

    context "with a keyword whose default value is a proc in a block that breaks out of its call" do
      let(:program_text) { <<~RUBY }
        def leave(number)
          give(number) { |a, b: proc { a + 1 }| show(b.call); break 3 }
        end
        show(leave(1))
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with a keyword whose default value is a proc in a block that returns from the method" do
      let(:program_text) { <<~RUBY }
        def give_once(number, &block)
          yield number
          number
        end
        def leave(number)
          give_once(number) { |a, b: proc { a }| return b.call + 3 }
          number
        end
        show(leave(1))
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a default value that writes the parameter before it" do
      let(:program_text) { <<~RUBY }
        pr = proc { |a, b = proc { a = a + 1; a + 10 }.call, c = a| show(a); show(b); show(c) }
        pr.call(1)
        pr.call(1, 5)
      RUBY

      it { is_expected.to eq("2\n12\n2\n1\n5\n1\n") }
    end

    context "with a block in the body that reads the same parameter as the one in the default value" do
      let(:program_text) { <<~RUBY }
        pr = proc { |a, b = proc { a + 1 }.call| held { a = a + b }; show(a) }
        pr.call(1)
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a proc that the block returns after its default value called it" do
      let(:program_text) { <<~RUBY }
        make = proc { |a, b = proc { a = a + 1; a }, c = b.call| show(c); b }
        first = make.call(1)
        second = make.call(5)
        show(first.call)
        show(second.call)
        show(first.call)
      RUBY

      it { is_expected.to eq("2\n6\n3\n7\n4\n") }
    end

    context "with a block that reads the parameters of the blocks around its default value" do
      let(:program_text) { <<~RUBY }
        base = 100
        pr = proc { |a, b = proc { |c, d = held { a + base + c }| d + 1 }.call(2)| show(b) }
        pr.call(10)
        base = 200
        pr.call(20)
      RUBY

      it { is_expected.to eq("113\n223\n") }
    end

    context "with a default value that reads an instance variable through a block" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(count) = @count = count
          def count = @count
          def run
            pr = proc { |a, b = held { @count = @count + a; count }| show(b) }
            pr.call(1)
            pr.call(2)
          end
        end
        Counter.new(5).run
      RUBY

      it { is_expected.to eq("6\n8\n") }
    end

    context "with a block called in a loop of a method that calls itself" do
      let(:program_text) { <<~RUBY }
        def count(number)
          pr = proc { |a, b = held { a + number }| b }
          total = 0
          while total < 3
            total = total + 1
            show(pr.call(total))
          end
          count(number + 10) if number < 15
        end
        count(10)
      RUBY

      it { is_expected.to eq("11\n12\n13\n21\n22\n23\n") }
    end

    context "with an instance that the body of a block reads after the default value created it" do
      let(:program_text) { <<~RUBY }
        pr = proc { |a, node = Node.new(a)| node.value = node.value + 1; show(node.value) }
        pr.call(1)
        pr.call(5, Node.new(8))
      RUBY

      it { is_expected.to eq("2\n9\n") }
    end

    context "with an instance that the next default value of a lambda reads" do
      let(:program_text) { <<~RUBY }
        f = ->(node = Node.new(4), b = node.value) { show(b) }
        f.call
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a block that captures an instance and a string in a default value" do
      let(:program_text) { <<~RUBY }
        pr = proc { |node, text, b = held { "\#{text}\#{node.value}" }| show_text(b); show_text(text) }
        pr.call(Node.new(4), "a")
        pr.call(Node.new(5), "b", "c")
      RUBY

      it { is_expected.to eq("a4\na\nc\nb\n") }
    end
  end
end

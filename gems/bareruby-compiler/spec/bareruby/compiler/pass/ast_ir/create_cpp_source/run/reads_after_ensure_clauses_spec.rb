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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        def ===(other) = self == other
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Node
        attr_reader :value
        def initialize(value) = @value = value
      end
      class TextError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class NodeError < StandardError
        attr_reader :node
        def initialize(node) = @node = node
      end
      def show_node(node) = show(node.value.to_s)
      def fail_node(value) = Primitive.raise_exception(NodeError.new(Node.new(value)))
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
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
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with an ensure clause that gives another object to the variable of the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 1
          rescue NodeError => e
            node = e.node
            show_node(node)
          ensure
            node = Node.new(7)
          end
          show_node(node)
          nil
        end
        run(0)
        run(1)
      RUBY

      it { is_expected.to eq("0\n7\n7\n") }
    end

    context "with an ensure clause that gives another string to the variable of the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          begin
            Primitive.raise_exception(TextError, "read #{n}")
          rescue TextError => e
            text = e.text
            show(text)
          ensure
            text = "last #{n}"
          end
          show(text)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("read 1\nlast 1\n") }
    end

    context "with an ensure clause that reads the variable and then gives it another object" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n)
          rescue NodeError => e
            node = e.node
          ensure
            show_node(node)
            node = Node.new(7)
          end
          show_node(node)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with an ensure clause that gives another object in both branches of a condition" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n)
          rescue NodeError => e
            node = e.node
          ensure
            if n < 2
              node = Node.new(6)
            else
              node = Node.new(7)
            end
          end
          show_node(node)
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("6\n7\n") }
    end

    context "with a break in the rescue clause that goes through the ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          while true
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
              break if n < 2
            ensure
              node = Node.new(7)
            end
            break
          end
          show_node(node)
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("7\n7\n") }
    end

    context "with a next in the rescue clause that goes through the ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          while n < 3
            n = n + 1
            show_node(node)
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
              next if n < 3
            ensure
              node = Node.new(7)
            end
          end
          show_node(node)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("5\n7\n7\n") }
    end

    context "with a retry of an outer begin that goes through the ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            show_node(node)
            n = n + 1
            fail_node(n) if n < 3
          rescue NodeError => e
            begin
              node = e.node
              retry
            ensure
              node = Node.new(6)
            end
          end
          show_node(node)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("5\n6\n6\n") }
    end

    context "with an ensure clause in a lambda that gives another object to the variable" do
      let(:program_text) { <<~RUBY }
        def run(n)
          look = lambda do |value|
            begin
              fail_node(value)
            rescue NodeError => e
              node = e.node
            ensure
              node = Node.new(7)
            end
            show_node(node)
            nil
          end
          look.call(n)
          look.call(n)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("7\n7\n") }
    end
  end
end

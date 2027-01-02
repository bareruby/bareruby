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

    context "with a rescue clause in a loop that assigns the object of its exception under a condition" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          n = 0
          while n < 3
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node if n == 2
              show_node(node)
            end
            node = Node.new(7)
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n2\n7\n") }
    end

    context "with a rescue clause in a loop that assigns the string of its exception under a condition" do
      let(:program_text) { <<~'RUBY' }
        def run
          text = "first"
          n = 0
          while n < 3
            n = n + 1
            begin
              Primitive.raise_exception(TextError, "read #{n}")
            rescue TextError => e
              text = e.text if n == 2
              show(text)
            end
            text = "last #{n}"
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("first\nread 2\nlast 2\n") }
    end

    context "with a rescue clause that gives another object to the variable before a retry" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          n = 0
          begin
            n = n + 1
            fail_node(n) if n < 4
          rescue NodeError => e
            node = e.node if n == 2
            show_node(node)
            node = Node.new(7)
            retry
          end
          show_node(node)
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n2\n7\n7\n") }
    end

    context "with a rescue clause in a loop whose ensure clause gives another object to the variable" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          n = 0
          while n < 3
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node if n == 2
              show_node(node)
            ensure
              node = Node.new(7)
            end
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n2\n7\n") }
    end

    context "with a second variable that takes the object of the exception under a condition" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          other = node
          n = 0
          while n < 3
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
              other = node if n == 2
              show_node(other)
            end
            other = Node.new(7)
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n2\n7\n") }
    end

    context "with a loop in the rescue clause that reads the object that its previous round assigned" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          n = 0
          while n < 2
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              round = 0
              while round < 2
                round = round + 1
                show_node(node)
                node = e.node
              end
            end
            node = Node.new(7)
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n1\n7\n2\n") }
    end

    context "with a rescue clause that assigns the object of its exception only to a variable that is nil" do
      let(:program_text) { <<~RUBY }
        def run
          node = Node.new(5)
          n = 0
          while n < 3
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              node ||= e.node
              show_node(node)
            end
            node = nil
          end
          nil
        end
        run
      RUBY

      it { is_expected.to eq("5\n2\n3\n") }
    end

    context "with a rescue clause in a lambda whose loop gives another object to the variable" do
      let(:program_text) { <<~RUBY }
        look = lambda do
          node = Node.new(5)
          n = 0
          while n < 3
            n = n + 1
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node if n == 2
              show_node(node)
            end
            node = Node.new(7)
          end
          nil
        end
        look.call
      RUBY

      it { is_expected.to eq("5\n2\n7\n") }
    end
  end
end

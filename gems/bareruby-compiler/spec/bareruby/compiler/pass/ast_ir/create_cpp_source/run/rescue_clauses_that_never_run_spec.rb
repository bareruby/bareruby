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
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class Node
        attr_reader :value
        def initialize(value) = @value = value
      end
      class OtherError < StandardError
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class NodeError < StandardError
        attr_reader :node
        def initialize(node) = @node = node
      end
      def show_node(node) = show(node.value.to_s)
      def twice
        yield
        yield
        nil
      end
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

    context "with a rescue clause after a body that raises nothing" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            show("body")
          rescue ReadError
            show_node(node)
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\nbody\nbody\n") }
    end

    context "with a rescue clause before the one that takes the exception" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            Primitive.raise_exception(OtherError) if n < 2
          rescue ReadError
            show_node(node)
          rescue OtherError
            show("other")
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\nother\n") }
    end

    context "with a lambda in the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            show("body")
          rescue ReadError
            look = -> { show_node(node) }
            look.call
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\nbody\nbody\n") }
    end

    context "with a block in the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            show("body")
          rescue ReadError
            twice { show_node(node) }
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\nbody\nbody\n") }
    end

    context "with a return in the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            show("body")
          rescue ReadError
            return node
          end
          Node.new(8)
        end
        show_node(run(1))
        show_node(run(2))
      RUBY

      it { is_expected.to eq("1\nbody\n8\nbody\n8\n") }
    end

    context "with a retry in the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            show_node(node)
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
              show_node(node)
            end
          rescue ReadError
            retry
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n1\n5\n2\n") }
    end

    context "with a retry in the rescue clause and a variable that a lambda captures" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            show("body")
            begin
              fail_node(n)
            rescue NodeError => e
              look = -> { show_node(node) }
              look.call if n < 1
              node = e.node
              show_node(node)
            end
          rescue ReadError
            retry
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("body\n1\nbody\n2\n") }
    end

    context "with another object that the variable takes in the body" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            node = Node.new(7)
            show_node(node)
          rescue ReadError
            show_node(node)
          end
          show_node(node)
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\n7\n7\n7\n7\n") }
    end

    context "with a lambda in the rescue clause and another object that the variable takes" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n)
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          node = Node.new(7)
          begin
            show("body")
          rescue ReadError
            look = -> { show_node(node) }
            look.call
          end
          show_node(node)
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("1\nbody\n7\n") }
    end

    context "with another variable that the rescue clause gives the object" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = Node.new(6)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            node = e.node
            show_node(node)
          end
          begin
            show("body")
          rescue ReadError
            other = node
          end
          show_node(other)
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\nbody\n6\nbody\n6\n") }
    end

    context "with a begin in the rescue clause that raises an exception and uses it later" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            show("body")
          rescue ReadError
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
            end
            show_node(node)
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("body\nbody\n") }
    end

    context "with a rescue clause around the read of an earlier round of a loop" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          while n < 3
            begin
              fail_node(n)
            rescue NodeError => e
              begin
                show("body")
              rescue ReadError
                show_node(node)
              end
              node = e.node
              show_node(node)
            end
            n = n + 1
          end
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("body\n1\nbody\n2\n") }
    end

    context "with a rescue clause that reads the variable of the rescue clause before it" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n)
          rescue NodeError => e
            begin
              Primitive.raise_exception
            rescue NodeError => e
              show("again")
            end
            begin
              show("body")
            rescue ReadError
              show_node(e.node)
            end
          end
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("again\nbody\n") }
    end

    context "with a variable of the same name in the rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n)
          rescue NodeError => e
            begin
              show("body")
            rescue ReadError
              begin
                Primitive.raise_exception
              rescue NodeError => e
                show("again")
              end
            end
            show_node(e.node)
          end
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("body\n1\n") }
    end
  end
end

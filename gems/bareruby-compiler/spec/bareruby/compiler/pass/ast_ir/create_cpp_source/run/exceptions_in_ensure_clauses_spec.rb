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
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
      end
      class Node
        attr_reader :value
        def initialize(value) = @value = value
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
    CPP

    context "with an ensure clause after a rescue clause that assigns the object of its exception to a variable" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_node(n) if n < 2
          rescue NodeError => e
            show_node(e.node)
          ensure
            begin
              fail_node(n) if 1 < n
            rescue NodeError => e
              node = e.node
              show_node(node)
            end
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with an ensure clause that reads the variable before its rescue clause assigns the object to it" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            show("body")
            return nil if n < 2
            Primitive.raise_exception(ReadError) if n < 3
            show("last")
          ensure
            show_node(node)
            begin
              fail_node(n) if n < 2
              fail_node(n) if 2 < n
            rescue NodeError => e
              node = e.node
              show_node(node)
            end
          end
          nil
        end
        run(1)
        begin
          run(2)
        rescue ReadError
          show("read")
        end
        run(3)
      RUBY

      it { is_expected.to eq("body\n5\n1\nbody\n5\nread\nbody\nlast\n5\n3\n") }
    end

    context "with an ensure clause in a loop that assigns the variable before it reads the variable" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(0)
          while n < 6
            begin
              n = n + 1
              next if n < 3
              break if 4 < n
              show("body")
            ensure
              node = Node.new(n)
              show_node(node)
              begin
                fail_node(n + 1)
              rescue NodeError => e
                node = e.node
                show_node(node)
              end
            end
          end
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("2\n3\nbody\n3\n4\nbody\n4\n5\n5\n6\n") }
    end

    context "with a rescue clause for two classes that reads the variable before an inner clause assigns the object" do
      let(:program_text) { <<~RUBY }
        def run(n)
          node = Node.new(5)
          begin
            fail_node(n) if n < 2
            Primitive.raise_exception(ReadError)
          rescue NodeError, ReadError
            show_node(node)
            begin
              Primitive.raise_exception
            rescue NodeError => e
              node = e.node
              show_node(node)
            rescue ReadError
              show("read")
            end
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n1\n5\nread\n") }
    end

    context "with a lambda in an ensure clause that reads the object of the exception" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            show("body")
            return nil if n < 2
            show("last")
          ensure
            begin
              fail_node(n)
            rescue NodeError => e
              node = e.node
              look = lambda { show_node(node) }
              look.call
            end
          end
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("body\n1\nbody\nlast\n2\n") }
    end

    context "with a block in an ensure clause that a method calls and that reads the object of the exception" do
      let(:program_text) { <<~RUBY }
        def keep(&block) = block.call
        def run(n)
          while n < 4
            begin
              n = n + 1
              next if n < 3
              show("last")
            ensure
              begin
                fail_node(n)
              rescue NodeError => e
                node = e.node
                keep { show_node(node) }
              end
            end
          end
          nil
        end
        run(1)
      RUBY

      it { is_expected.to eq("2\nlast\n3\nlast\n4\n") }
    end
  end
end

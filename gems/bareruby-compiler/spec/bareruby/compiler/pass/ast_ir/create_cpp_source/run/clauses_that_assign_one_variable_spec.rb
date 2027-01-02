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
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
      end
      class CloseError < StandardError
      end
      class Node
        attr_reader :value
        def initialize(value) = @value = value
      end
      class Holder
        attr_accessor :node
      end
      class NodeError < StandardError
        attr_reader :node
        def initialize(node) = @node = node
      end
      def show_node(node) = show(node ? node.value.to_s : "none")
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
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a rescue clause and an ensure clause that take the objects of their exceptions" do
      let(:program_text) { <<~RUBY }
        def store(holder, n)
          begin
            Primitive.raise_exception(NodeError.new(holder.node)) if n < 2
            show("body")
          rescue NodeError => e
            node = e.node
            show_node(node)
          ensure
            begin
              made = Node.new(n)
              Primitive.raise_exception(NodeError.new(made)) if 1 < n
              show("made")
            rescue NodeError => e
              node = e.node
              show_node(node)
              holder.node = made
            end
          end
          nil
        end
        holder = Holder.new
        store(holder, 1)
        store(holder, 2)
        store(holder, 1)
        store(holder, 3)
        show_node(holder.node)
      RUBY

      it { is_expected.to eq("none\nmade\nbody\n2\n2\nmade\nbody\n3\n3\n") }
    end

    context "with clauses that assign strings and an object that a later run of the begin raises" do
      let(:program_text) { <<~'RUBY' }
        def store(holder, n)
          begin
            Primitive.raise_exception(NodeError.new(holder.node)) if n < 2
            show("body")
          rescue NodeError => e
            show_node(e.node)
            text = "r#{n}"
            show(text)
          ensure
            text = "e#{n}"
            show(text)
          end
          holder.node = Node.new(n)
          nil
        end
        holder = Holder.new
        store(holder, 1)
        store(holder, 2)
        store(holder, 1)
        show_node(holder.node)
      RUBY

      it { is_expected.to eq("none\nr1\ne1\nbody\ne2\n2\nr1\ne1\n1\n") }
    end

    context "with a rescue clause and an ensure clause that assign strings after a string in an if of the begin" do
      let(:program_text) { <<~'RUBY' }
        def read(n)
          begin
            if n < 3
              show("a#{n}")
              Primitive.raise_exception(ReadError) if n < 2
            end
            show("body")
          rescue ReadError
            text = "r#{n}"
            show(text)
          ensure
            text = "e#{n}"
            show(text)
          end
          nil
        end
        read(1)
        read(2)
        read(3)
      RUBY

      it { is_expected.to eq("a1\nr1\ne1\na2\nbody\ne2\nbody\ne3\n") }
    end

    context "with rescue clauses that assign strings after a string in a loop of the begin" do
      let(:program_text) { <<~'RUBY' }
        def read(n)
          text = nil
          begin
            while n < 4
              show("a#{n}")
              Primitive.raise_exception(ReadError) if n < 2
              Primitive.raise_exception(CloseError)
            end
            show("body")
          rescue ReadError
            text = "r#{n}"
            show(text)
          rescue CloseError
            text = "c#{n}"
            show(text)
          end
          nil
        end
        read(1)
        read(2)
        read(4)
      RUBY

      it { is_expected.to eq("a1\nr1\na2\nc2\nbody\n") }
    end
  end
end

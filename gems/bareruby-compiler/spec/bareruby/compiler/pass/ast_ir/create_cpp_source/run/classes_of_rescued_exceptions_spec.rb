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
      class Holder
        attr_accessor :node
      end
      class OtherError < StandardError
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

    context "with exceptions of two classes of which only one keeps the object of the variable" do
      let(:program_text) { <<~RUBY }
        def run(holder, n)
          begin
            begin
              Primitive.raise_exception(ReadError, "read") if n < 2
            rescue ReadError => e
              node = Node.new(n)
              show(e.text)
            end
            n = n + 1
            Primitive.raise_exception(OtherError) if n < 4
            Primitive.raise_exception(NodeError.new(node)) if n < 5
          rescue OtherError
            holder.node = node
            retry
          end
          nil
        end
        holder = Holder.new
        begin
          run(holder, 1)
        rescue NodeError => e
          show_node(e.node)
        end
        show_node(holder.node)
      RUBY

      it { is_expected.to eq("read\n1\n1\n") }
    end
  end
end

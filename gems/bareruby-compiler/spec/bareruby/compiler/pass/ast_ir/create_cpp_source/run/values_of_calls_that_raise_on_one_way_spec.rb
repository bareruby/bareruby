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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
        def raise(...) = Primitive.raise_exception(...)
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Range
        def begin = @begin
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Float
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Float, other: Float }
      end
      class String
      end
      class Exception
      end
      class TypeError < Exception
      end
      class Boom < Exception
      end
      def boom = raise(Boom)
      def seen(number)
        show(number)
        number
      end
      class Tool
      end
      def tool(number) = number < 5 ? nil : Tool.new
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Float::less(float self, float other) { return self < other; }
    CPP

    context "with a method of NilClass that always raises" do
      let(:program_text) { <<~RUBY }
        class Tool
          def go(number) = number + 1
        end
        class NilClass
          def go(number) = boom
        end
        def run(number)
          value = tool(number).go(seen(number))
          show(value)
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("1\n4\n6\n7\n") }
    end

    context "with a method of another class that always raises" do
      let(:program_text) { <<~RUBY }
        class Tool
          def go(number) = boom
        end
        class NilClass
          def go(number) = number + 1
        end
        def last(number) = tool(number).go(seen(number))
        def run(number)
          show(last(number))
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("1\n2\n6\n4\n") }
    end

    context "with methods that always raise and a block with a break that never runs" do
      let(:program_text) { <<~RUBY }
        class Tool
          def go(number) = yield(number)
        end
        class NilClass
          def go(number) = yield(number + 1)
        end
        def run(number)
          value = tool(number).go(number) { |x| show(x); boom; break 5 }
          show(value)
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("2\n4\n6\n4\n") }
    end

    context "with operators whose values are operands" do
      let(:program_text) { <<~RUBY }
        class Tool
          def +(number) = number + 1
        end
        class NilClass
          def +(number) = boom
        end
        def run(number)
          show(seen(3) + (tool(number) + seen(number)))
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("3\n1\n4\n3\n6\n10\n") }
    end

    context "with a condition" do
      let(:program_text) { <<~RUBY }
        class Tool
          def go(number) = number < 7
        end
        class NilClass
          def go(number) = boom
        end
        def run(number)
          show(tool(number).go(number) ? 2 : 3)
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
        run(8)
      RUBY

      it { is_expected.to eq("4\n2\n3\n") }
    end

    context "with strings that the methods create" do
      let(:program_text) { <<~'RUBY' }
        WORD = "six"
        class Tool
          def go(number) = "tool #{WORD}"
        end
        class NilClass
          def go(number)
            $text = "nil #{WORD}"
            boom
          end
        end
        def run(number)
          text = tool(number).go(number)
          show(text)
        rescue Boom
          show(4)
        end
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("4\ntool six\n") }
    end

    context "with a Float, an object, a range, an array and a Proc" do
      let(:program_text) { <<~RUBY }
        class Tool
          attr_reader :kept
          def initialize = @kept = 7
          def float = 1.5
          def itself = self
          def range = (8..9)
          def array = [10, 11]
          def block = -> { 12 }
        end
        class NilClass
          def float = boom
          def itself = boom
          def range = boom
          def array = boom
          def block = boom
        end
        def float(number)
          value = tool(number).float
          show(value < 2.0 ? 6 : 5)
        end
        def object(number)
          value = tool(number).itself
          show(value.kept)
        end
        def range(number)
          value = tool(number).range
          show(value.begin)
        end
        def array(number)
          value = tool(number).array
          first = value[0]
          show(first) if first
        end
        def block(number)
          value = tool(number).block
          show(value.call)
        end
        def run(number)
          float(number)
          object(number)
          range(number)
          array(number)
          block(number)
        rescue Boom
          show(4)
        end
        run(6)
        run(1)
      RUBY

      it { is_expected.to eq("6\n7\n8\n10\n12\n4\n") }
    end

    context "with a raise whose argument is nil" do
      let(:program_text) { <<~RUBY }
        class Tool
          def go(number) = number
        end
        class NilClass
          def go(number) = raise(number < 0 ? Boom.new : nil)
        end
        def run(number)
          value = pass(number) { |x| tool(x).go(x) }
          show(value)
        rescue TypeError
          show(4)
        end
        def pass(number) = yield(number)
        run(1)
        run(6)
      RUBY

      it { is_expected.to eq("4\n6\n") }
    end
  end
end

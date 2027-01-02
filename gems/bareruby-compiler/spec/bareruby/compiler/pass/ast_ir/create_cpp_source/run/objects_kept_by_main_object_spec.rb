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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
      end
      class Label
        attr_accessor :text
      end
      def name(n) = "m#{n}"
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
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a loop that keeps the string of the run before it" do
      let(:program_text) { <<~RUBY }
        label = Label.new
        label.text = "none"
        @kept = "none"
        i = 0
        while i < 3
          text = label.text
          label.text = name(i)
          show(@kept)
          @kept = text
          i = i + 1
        end
        show(@kept)
      RUBY

      it { is_expected.to eq("none\nnone\nm0\nm1\n") }
    end

    context "with a loop that calls a method that keeps a string" do
      let(:program_text) { <<~RUBY }
        def keep(text)
          @kept = text
        end
        label = Label.new
        label.text = "none"
        i = 0
        while i < 4
          label.text = name(i)
          keep(label.text) if i == 1
          i = i + 1
        end
        show(@kept) if @kept
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with a loop that keeps an instance and the string in it" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 4
          label = Label.new
          label.text = name(i)
          @label = label if i == 1
          i = i + 1
        end
        show(@label.text) if @label
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with a loop that keeps a string in an array" do
      let(:program_text) { <<~RUBY }
        @texts = ["a", "b"]
        i = 0
        while i < 4
          text = name(i)
          @texts[0] = text if i == 1
          i = i + 1
        end
        show(@texts[0])
        show(@texts[1])
      RUBY

      it { is_expected.to eq("m1\nb\n") }
    end

    context "with a loop that keeps a lambda and the string that it reads" do
      let(:program_text) { <<~'RUBY' }
        def reader(n)
          text = name(n)
          -> { "#{text}!" }
        end
        @reader = reader(9)
        i = 0
        while i < 4
          made = reader(i)
          @reader = made if i == 1
          i = i + 1
        end
        show(@reader.call)
      RUBY

      it { is_expected.to eq("m1!\n") }
    end

    context "with an until loop that a next ends the run of" do
      let(:program_text) { <<~RUBY }
        i = 0
        until i == 4
          text = name(i)
          i = i + 1
          next unless i == 2
          @kept = text
        end
        show(@kept) if @kept
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with a loop that a break leaves" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          j = 0
          while true
            text = name(j)
            @kept = text if j == i
            break if j == 3
            j = j + 1
          end
          show(@kept) if @kept
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\n") }
    end

    context "with a loop that an exception leaves" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          begin
            j = 0
            while true
              text = name(j)
              @kept = text if j == i
              Primitive.raise_exception(ReadError) if j == 3
              j = j + 1
            end
          rescue ReadError
            show(@kept) if @kept
          end
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\n") }
    end

    context "with a begin that a retry runs again" do
      let(:program_text) { <<~RUBY }
        i = 0
        begin
          text = name(i)
          @kept = text if i == 1
          i = i + 1
          Primitive.raise_exception(ReadError) if i < 4
        rescue ReadError
          retry
        end
        show(@kept) if @kept
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with a method whose loop keeps a string" do
      let(:program_text) { <<~RUBY }
        def keep
          i = 0
          while i < 4
            text = name(i)
            @kept = text if i == 1
            i = i + 1
          end
        end
        keep
        show(@kept) if @kept
      RUBY

      it { expect(files.fetch("main.cpp")).to include("int main() {\n  ::BareRuby::aot::Object main_object{};\n") }
      it { is_expected.to eq("m1\n") }
    end
  end
end

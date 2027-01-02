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
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
        def nil? = true
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Range
        def begin = @begin
        def end = @end
      end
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
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a recursive method that returns an array of the strings that it makes" do
      let(:program_text) { <<~'RUBY' }
        def names(n)
          return ["z", nil] if n == 0
          before = names(n - 1)[0]
          ["#{before}#{n}", before]
        end
        first = names(3)
        second = names(0)
        show(first[0] || "")
        show(first[1] || "")
        show(second[0] || "")
      RUBY

      it { is_expected.to eq("z123\nz12\nz\n") }
    end

    context "with a loop that stores the strings that it makes in an array" do
      let(:program_text) { <<~'RUBY' }
        names = ["", "", ""]
        i = 0
        while i < 5
          names[0] = names[1] if i == 9
          names[1] = "i#{i}" if i == 2
          names[2] = "i#{i}" if i == 3
          names[0] = "i#{i}"
          i = i + 1
        end
        show(names[0] || "")
        show(names[1] || "")
        show(names[2] || "")
      RUBY

      it { is_expected.to eq("i4\ni2\ni3\n") }
    end

    context "with a method that stores a string in an array that a variable of its caller keeps" do
      let(:program_text) { <<~'RUBY' }
        def store(names, n) = names[0] = "n#{n}"
        names = [""]
        store(names, 1)
        old = names[0]
        store(names, 2)
        show(old || "")
        show(names[0] || "")
        store(names, 2)
        show(names[0] || "")
      RUBY

      it { is_expected.to eq("n1\nn2\nn2\n") }
    end

    context "with an array of arrays that a method returns with the strings that it makes" do
      let(:program_text) { <<~'RUBY' }
        def table(n) = [["a#{n}", ""], ["", "b#{n + 1}"]]
        rows = table(1)
        table(5)
        left = rows[0]
        right = rows[1]
        show(left[0] || "") if left
        show(right[1] || "") if right
      RUBY

      it { is_expected.to eq("a1\nb2\n") }
    end

    context "with a range that a method returns with the strings that it makes" do
      let(:program_text) { <<~'RUBY' }
        def span(n) = ("a#{n}".."b#{n + 1}")
        first = span(1)
        second = span(3)
        show(first.begin)
        show(first.end)
        show(second.begin)
      RUBY

      it { is_expected.to eq("a1\nb2\na3\n") }
    end
  end
end

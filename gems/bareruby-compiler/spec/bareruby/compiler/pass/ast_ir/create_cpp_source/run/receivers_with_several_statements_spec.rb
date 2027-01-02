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
        def raise(...) = Primitive.raise_exception(...)
        def itself = self
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
        def or_zero = 0
        def item=(value)
          show(value)
        end
      end
      class Bool
        def ! = self ? false : true
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-@, function: :negative, returns: Int, parameters: { self: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        def or_zero = self
      end
      class String
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
        def each
          index = 0
          while index < Primitive.array_length
            yield Primitive.array_element(index)
            index = index + 1
          end
        end
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Box
        attr_accessor :item, :rest
        def initialize(item, rest)
          @item = item
          @rest = rest
        end
        def add(number) = @item + number
      end
      class Label
        attr_accessor :text
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::negative(int32_t value) { return -value; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
    CPP

    context "with an assignment before the value of a receiver" do
      let(:program_text) { <<~RUBY }
        x = 0
        show((x = 2; 4) + 1)
        show(x)
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a receiver between begin and end" do
      let(:program_text) { <<~RUBY }
        x = 0
        show(begin; x = 2; 4; end + 1)
        show(x)
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a call of a method written in Ruby as the value of a receiver" do
      let(:program_text) { <<~RUBY }
        box = Box.new(3, nil)
        show((show(5); box.add(1)) + 1)
      RUBY

      it { is_expected.to eq("5\n5\n") }
    end

    context "with receivers in receivers and an argument" do
      let(:program_text) { <<~RUBY }
        show(((show(1); show(2)); (show(3); 4) + 5) + (show(6); 7))
      RUBY

      it { is_expected.to eq("1\n2\n3\n6\n16\n") }
    end

    context "with the operands of unary operators" do
      let(:program_text) { <<~RUBY }
        x = 0
        show(-(show(1); 3))
        show(4) if !(x = 2; false)
        show(x)
      RUBY

      it { is_expected.to eq("1\n-3\n4\n2\n") }
    end

    context "with the condition of a loop" do
      let(:program_text) { <<~RUBY }
        x = 0
        while (x = x + 1; x) < 4
          show(x)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with receivers that may be nil" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : number
        show((show(1); pick(1)).or_zero)
        show((show(2); pick(5)).or_zero)
      RUBY

      it { is_expected.to eq("1\n0\n2\n5\n") }
    end

    context "with safe navigation calls" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number, nil)
        show((show(1); pick(1))&.item || 8)
        show((show(2); pick(5))&.item || 9)
      RUBY

      it { is_expected.to eq("1\n8\n2\n5\n") }
    end

    context "with an assignment to an attribute" do
      let(:program_text) { <<~RUBY }
        box = Box.new(3, nil)
        (show(1); box).item = 7
        show(box.item)
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with a read of an element and an assignment to it" do
      let(:program_text) { <<~RUBY }
        array = [3, 4]
        show((show(1); array)[1])
        (show(2); array)[1] = 7
        show(array[1])
      RUBY

      it { is_expected.to eq("1\n4\n2\n7\n") }
    end

    context "with a call with a block" do
      let(:program_text) { <<~RUBY }
        (show(1); [3, 4]).each { |number| show(number) }
      RUBY

      it { is_expected.to eq("1\n3\n4\n") }
    end

    context "with a class and a new object" do
      let(:program_text) { <<~RUBY }
        show((box = (show(1); Box).new(3, nil); box).item + box.item)
      RUBY

      it { is_expected.to eq("1\n6\n") }
    end

    context "with a return before the value of a receiver" do
      let(:program_text) { <<~RUBY }
        def pick(number)
          (return 5 if number < 2; number) + 10
        end
        show(pick(1))
        show(pick(3))
      RUBY

      it { is_expected.to eq("5\n13\n") }
    end

    context "with a break before the value of a receiver" do
      let(:program_text) { <<~RUBY }
        x = 0
        while true
          show((x = x + 1; break if 2 < x; x) + 10)
        end
      RUBY

      it { is_expected.to eq("11\n12\n") }
    end

    context "with a raise before the value of a receiver" do
      let(:program_text) { <<~RUBY }
        def pick(number)
          (raise(StandardError) if number < 2; number) + 10
        rescue StandardError
          5
        end
        show(pick(1))
        show(pick(3))
      RUBY

      it { is_expected.to eq("5\n13\n") }
    end

    context "with new objects that a loop keeps" do
      let(:program_text) { <<~RUBY }
        x = 0
        box = nil
        while x < 3
          box = (x = x + 1; Box.new(x, box)).itself
        end
        while box
          show(box.item)
          box = box.rest
        end
      RUBY

      it { is_expected.to eq("3\n2\n1\n") }
    end

    context "with new strings that a loop keeps" do
      let(:program_text) { <<~RUBY }
        label = Label.new
        older = Label.new
        x = 0
        while x < 3
          x = x + 1
          (older.text = label.text; label).text = "m\#{x}"
        end
        show(older.text || "nil")
        show(label.text || "nil")
      RUBY

      it { is_expected.to eq("m2\nm3\n") }
    end

    context "with empty receivers" do
      let(:program_text) { <<~RUBY }
        show(().or_zero + 1)
        show(begin; end.or_zero + 2)
        show(()&.item || 3)
        ().item = 4
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end
  end
end

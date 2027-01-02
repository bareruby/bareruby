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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Box
        attr_accessor :item
        def initialize(item) = @item = item
        def add(number, other) = @item + number + other
      end
      class Switch
        def initialize(block) = @block = block
        def press = @block.call
        def value=(number)
          press
        end
      end
      class Pair
        def first(number, other) = number
      end
      class Reversed < Pair
        def first(number, other) = super(number, (number = 8))
      end
      def first(number, other) = number
      def read(box, number) = box.item + number
      def pass(number, other) = yield(number, other)
      def call = yield
      def late(number) = yield(number, (number = 8))
      def fail_with(number) = raise(StandardError)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a variable that a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, (number = 2)))
        show(number)
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a variable that the statements of a later argument assign" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, (show(5); number += 1; 3)))
        show(number)
      RUBY

      it { is_expected.to eq("5\n1\n2\n") }
    end

    context "with a variable that a condition of a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, (number < 2 ? (number = 6) : 3)))
        show(number)
      RUBY

      it { is_expected.to eq("1\n6\n") }
    end

    context "with a variable that a loop of a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, (number += 1 while number < 5; 3)))
        show(number)
      RUBY

      it { is_expected.to eq("1\n5\n") }
    end

    context "with a variable that a rescue clause of a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, (begin; fail_with(3); rescue StandardError; number = 7; end)))
        show(number)
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with a variable that the block of a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show(first(number, call { number = 4 }))
        show(number)
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with a variable that the lambda that a later argument calls assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        change = -> { number = 4 }
        show(first(number, change.call))
        show(number)
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with a variable that the Proc that an object keeps for a later argument assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        switch = Switch.new(-> { number = 4 })
        show(first(number, switch.press))
        show(number)
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with a variable that the method of an assignment to an attribute assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        switch = Switch.new(-> { number = 4 })
        show((switch.value = number))
        show(number)
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with a variable that an argument of its own call assigns" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        show(box.add(2, (box = Box.new(5); 3)))
        show(box.item)
      RUBY

      it { is_expected.to eq("6\n5\n") }
    end

    context "with a variable that an argument after safe navigation assigns" do
      let(:program_text) { <<~RUBY }
        box = nil
        box = Box.new(1) if first(1, 2) < 2
        sum = box&.add((box = nil; 2), 3)
        show(sum ? sum : 0)
        show(box ? 1 : 0)
      RUBY

      it { is_expected.to eq("6\n0\n") }
    end

    context "with a variable that an argument assigns after a test found it" do
      let(:program_text) { <<~RUBY }
        number = nil
        number = 1 if first(1, 2) < 2
        show(number ? first(number, (number = nil; 3)) : 0)
        show(number ? 1 : 0)
      RUBY

      it { is_expected.to eq("1\n0\n") }
    end

    context "with a variable that a later element of an array assigns" do
      let(:program_text) { <<~RUBY }
        number = 1
        show([number, (number = 2)][0])
        show(number)
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a variable that a later value of a yield assigns" do
      let(:program_text) { <<~RUBY }
        show(late(3) { |number, other| number + other })
      RUBY

      it { is_expected.to eq("11\n") }
    end

    context "with a variable that a later argument of super assigns" do
      let(:program_text) { <<~RUBY }
        show(Reversed.new.first(3, 4))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "when a later argument changes the object of a variable" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        show(read(box, (box.item = 5)))
      RUBY

      it { is_expected.to eq("10\n") }
    end

    context "with the source for variables that no later operand assigns" do
      let(:program_text) { <<~RUBY }
        def total(box, number, &block)
          other = number + 1
          box.add(number, block.call(other, number))
        end
        total(Box.new(1), 2) { |number, other| first(number, other) }
      RUBY

      it { expect(files.fetch("main.cpp")).to include("::BareRuby::aot::add_6(box_27, number_28, arg_31)") }
    end
  end
end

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
        def !=(other) = self == other ? false : true
      end
      class Object < BasicObject
        def raise(...) = Primitive.raise_exception(...)
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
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
        Primitive.native_def :-@, function: :minus, returns: Int, parameters: { self: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        def succ = self + 1
        def add(other = 10, by: 0) = self + other + by
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class NoMethodError < StandardError
      end
      class Box
        attr_accessor :item
        attr_reader :block
        def initialize(item, &block)
          @item = item
          @block = block
        end
        def run = @block.call(@item)
        def each = yield(@item)
        def [](index) = @item + index
        def []=(index, value)
          @item = index + value
          70
        end
      end
      def give(value) = yield(value)
      def pair(first, second) = yield(first, second)
      def call_with(value, &block) = block.call(value)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value) { return -value; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with a method that yields one value" do
      let(:program_text) { "show(give(3, &:succ))\n" }

      it { is_expected.to eq("4\n") }
    end

    context "with a method that yields two values" do
      let(:program_text) { "show(pair(3, 4, &:add))\n" }

      it { is_expected.to eq("7\n") }
    end

    context "with a method that calls its block" do
      let(:program_text) { "show(call_with(3, &:succ))\n" }

      it { is_expected.to eq("4\n") }
    end

    context "with a method that yields one value and then two" do
      let(:program_text) { <<~RUBY }
        def both
          show(yield(1))
          show(yield(1, 2))
        end
        both(&:add)
      RUBY

      it { is_expected.to eq("11\n3\n") }
    end

    context "with a method that yields nil as the second value" do
      let(:program_text) { <<~RUBY }
        class Integer
          def tell(other = 5) = other ? self + other : self
        end
        def all
          show(yield(7))
          show(yield(7, nil))
          show(yield(1, nil))
          show(yield(1, 1))
        end
        all(&:tell)
      RUBY

      it { is_expected.to eq("12\n7\n1\n2\n") }
    end

    context "with a method that yields keyword arguments" do
      let(:program_text) { <<~RUBY }
        def all
          show(yield(1))
          show(yield(1, by: 5))
          show(yield(1, 2, by: 3))
        end
        all(&:add)
      RUBY

      it { is_expected.to eq("11\n16\n6\n") }
    end

    context "with methods that pass their block on" do
      let(:program_text) { <<~RUBY }
        def named(value, &block) = give(value, &block)
        def unnamed(value, &) = give(value, &)
        def forward(...) = give(...)
        show(named(3, &:succ))
        show(unnamed(4, &:add))
        show(forward(3, &:succ))
      RUBY

      it { is_expected.to eq("4\n14\n4\n") }
    end

    context "with a method that yields the arguments that it forwards" do
      let(:program_text) { <<~RUBY }
        class Proc
          def lead(...) = call(4, ...)
        end
        def lead(&block) = block.lead(5)
        show(lead(&:add))
      RUBY

      it { is_expected.to eq("9\n") }
    end

    context "with objects that keep the block" do
      let(:program_text) { <<~RUBY }
        show(Box.new(3, &:succ).run)
        show(Box.new(5, &:-@).run)
      RUBY

      it { is_expected.to eq("4\n-5\n") }
    end

    context "with a block that an object keeps and passes to a method that yields two values" do
      let(:program_text) { "show(pair(3, 4, &Box.new(0, &:add).block))\n" }

      it { is_expected.to eq("7\n") }
    end

    context "with a block passed to super" do
      let(:program_text) { <<~RUBY }
        class Wide < Box
          def each = super(&:succ)
        end
        show(Wide.new(4).each)
      RUBY

      it { is_expected.to eq("5\n") }
    end

    context "with a block that super passes on" do
      let(:program_text) { <<~RUBY }
        class Wide < Box
          def each = super
        end
        show(Wide.new(4).each(&:succ))
      RUBY

      it { is_expected.to eq("5\n") }
    end

    context "with calls with safe navigation" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number)
        show(pick(5)&.each(&:succ) || 50)
        show(pick(1)&.each(&:succ) || 50)
      RUBY

      it { is_expected.to eq("6\n50\n") }
    end

    context "with proc" do
      let(:program_text) { <<~RUBY }
        show(proc(&:succ).call(3))
        add = proc(&:add)
        show(add.call(4))
        show(add.call(4, 5))
      RUBY

      it { is_expected.to eq("4\n14\n9\n") }
    end

    context "with lambda" do
      let(:program_text) { <<~RUBY }
        show(lambda(&:succ).call(3))
        add = lambda(&:add)
        show(add.call(4))
        show(add.call(4, 5))
      RUBY

      it { is_expected.to eq("4\n14\n9\n") }
    end

    context "with methods of the same name that yield different numbers of values" do
      let(:program_text) { <<~RUBY }
        class Pair
          def each = yield(1, 2)
        end
        show(Box.new(3).each(&:succ))
        show(Box.new(3).each(&:add))
        show(Pair.new.each(&:add))
      RUBY

      it { is_expected.to eq("4\n13\n3\n") }
    end

    context "with the names of operators" do
      let(:program_text) { <<~RUBY }
        box = Box.new(4)
        show(pair(3, 4, &:+))
        show(give(3, &:-@))
        show(pair(box, 2, &:[]))
        def three(first, second, third) = yield(first, second, third)
        show(three(box, 2, 3, &:[]=))
        show(box.item)
        show(pair(3, 4, &:!=) ? 1 : 2)
      RUBY

      it { is_expected.to eq("7\n-3\n6\n70\n5\n1\n") }
    end

    context "with the names of attributes" do
      let(:program_text) { <<~RUBY }
        box = Box.new(4)
        show(give(box, &:item))
        show(pair(box, 9, &:item=))
        show(box.item)
      RUBY

      it { is_expected.to eq("4\n9\n9\n") }
    end

    context "with the name of a method that a program defines with an equal sign" do
      let(:program_text) { <<~RUBY }
        class Lamp
          attr_reader :level
          def level=(value)
            @level = value
            60
          end
        end
        lamp = Lamp.new
        show(pair(lamp, 9, &:level=))
        show(lamp.level || 0)
      RUBY

      it { is_expected.to eq("60\n9\n") }
    end

    context "with parentheses and begin around the name" do
      let(:program_text) { <<~RUBY }
        show(give(3, &(:succ)))
        show(give(3, &(show(1); :succ)))
        show(give(3, &begin; show(2); :succ; end))
      RUBY

      it { is_expected.to eq("4\n1\n4\n2\n4\n") }
    end

    context "with a loop and a block around the call" do
      let(:program_text) { <<~RUBY }
        number = 0
        while number < 2
          number = give(number, &:succ)
          show(number)
        end
        give(4) { |value| show(give(value, &:succ)) }
      RUBY

      it { is_expected.to eq("1\n2\n5\n") }
    end

    context "with receivers of two classes" do
      let(:program_text) { <<~RUBY }
        class Integer
          def tell = show(5)
        end
        class NilClass
          def tell = show(6)
        end
        def both
          yield 1
          yield nil
        end
        both(&:tell)
      RUBY

      it { is_expected.to eq("5\n6\n") }
    end

    context "with a receiver that may be nil and a method that nil does not have" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : number
        def try(number)
          give(pick(number), &:succ)
        rescue NoMethodError
          40
        end
        show(try(3))
        show(try(1))
      RUBY

      it { is_expected.to eq("4\n40\n") }
    end

    context "with call as the name" do
      let(:program_text) { <<~RUBY }
        show(give(-> { 5 }, &:call))
        show(pair(->(number) { number + 1 }, 7, &:call))
      RUBY

      it { is_expected.to eq("5\n8\n") }
    end

    context "with new as the name" do
      let(:program_text) { "show(pair(Box, 8, &:new).item)\n" }

      it { is_expected.to eq("8\n") }
    end

    context "with a Proc whose caller passes a block" do
      let(:program_text) { "show(proc(&:each).call(Box.new(3)) { |value| value + 1 })\n" }

      it { is_expected.to eq("4\n") }
    end

    context "with a method that takes no block" do
      let(:program_text) { <<~RUBY }
        def ignore = 40
        show(ignore(&:succ))
      RUBY

      it { is_expected.to eq("40\n") }
    end

    context "with a method that yields no value" do
      let(:program_text) { <<~RUBY }
        def none = yield
        none(&:succ)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:53: wrong number of arguments (given 0, expected 1)") }
    end

    context "with the name of a method that does not exist" do
      let(:program_text) { <<~RUBY }
        give(3, &:nothing)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:53: no definition of 'nothing' accepts this call") }
    end

    context "with more values than the method takes" do
      let(:program_text) { <<~RUBY }
        pair(3, 4, &:succ)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:53: wrong number of arguments (given 1, expected 0)") }
    end
  end
end

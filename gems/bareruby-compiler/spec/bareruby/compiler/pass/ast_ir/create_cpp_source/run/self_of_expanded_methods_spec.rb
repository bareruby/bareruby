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
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Item
        def initialize(value)
          @value = value
        end
        def value = @value
        # Calls of a method that uses an instance variable are not expanded.
        def give(number)
          yield(@value + number)
          nil
        end
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an expanded method that calls a method of self in a block" do
      let(:program_text) { <<~RUBY }
        class Item
          def visit(number)
            yield(number)
            give(2) { |x| show(x + value) }
            nil
          end
        end
        Item.new(3).visit(1) { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n8\n") }
    end

    context "with an expanded method that passes a block to a method of self in a block" do
      let(:program_text) { <<~RUBY }
        class Item
          def visit(number)
            yield(number)
            give(2) { |x| give(1) { |y| show(y) } }
            nil
          end
        end
        Item.new(3).visit(2) { |x| show(x) }
      RUBY

      it { is_expected.to eq("2\n4\n") }
    end

    context "with an expanded method of an integer that reads self in a lambda" do
      let(:program_text) { <<~RUBY }
        class Integer
          def visit(number)
            yield(number)
            show(->(x) { x + self }.call(number))
            nil
          end
        end
        5.visit(2) { |x| show(x) }
      RUBY

      it { is_expected.to eq("2\n7\n") }
    end

    context "with an expanded method that a loop calls on another object each time" do
      let(:program_text) { <<~RUBY }
        class Item
          def visit(number)
            yield(number)
            give(2) { |x| show(x + value) }
            nil
          end
        end
        i = 0
        while i < 3
          Item.new(i).visit(7) { |x| show(x) }
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("7\n2\n7\n4\n7\n6\n") }
    end

    context "with an expanded method that returns a lambda that calls a method of self" do
      let(:program_text) { <<~RUBY }
        class Item
          def reader(number)
            yield(number)
            -> { value }
          end
        end
        first = Item.new(4).reader(1) { |x| show(x) }
        second = Item.new(9).reader(2) { |x| show(x) }
        show(first.call)
        show(second.call)
      RUBY

      it { is_expected.to eq("1\n2\n4\n9\n") }
    end

    context "with an expanded method whose block calls another object and the method around it uses its own self" do
      let(:program_text) { <<~RUBY }
        class Item
          def visit(number)
            yield(number)
            give(2) { |x| show(x + value) }
            nil
          end
          def pass(other)
            other.visit(1) { |x| give(x) { |y| show(y + value) } }
            nil
          end
        end
        Item.new(3).pass(Item.new(100))
      RUBY

      it { is_expected.to eq("7\n202\n") }
    end
  end
end

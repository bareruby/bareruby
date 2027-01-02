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
        def initialize; end
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with instance variables that initialize assigns and methods add to" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
            @step = 2
          end
          def advance
            @count = @count + @step
          end
          def count = @count
        end
        counter = Counter.new(3)
        counter.advance
        show(counter.advance)
        show(counter.count)
      RUBY

      it { is_expected.to eq("7\n7\n") }
    end

    context "with instance variables that initialize, a method and an attribute reader read before the assignments" do
      let(:program_text) { <<~RUBY }
        class Early
          attr_reader :late
          def initialize(value)
            show(@first)
            peek
            show(late)
            @first = value
            @second = value
            @late = value
            peek
          end
          def peek = show(@second)
          def first = @first
        end
        early = Early.new(5)
        show(early.first)
        show(early.late)
      RUBY

      it { is_expected.to eq("nil\nnil\nnil\n5\n5\n5\n") }
    end

    context "with instance variables that initialize assigns in both sides of an if, in one side and after a return" do
      let(:program_text) { <<~RUBY }
        class Branched
          def initialize(value)
            if value < 3
              @both = 1
            else
              @both = 2
            end
            @one = value if value < 3
            return if value < 2
            @last = value
          end
          def show_all
            show(@both)
            show(@one)
            show(@last)
          end
        end
        Branched.new(1).show_all
        Branched.new(2).show_all
        Branched.new(5).show_all
      RUBY

      it { is_expected.to eq("1\n1\nnil\n1\n2\n2\n2\nnil\n5\n") }
    end

    context "with initializes that call the initialize of their superclass, which reads a variable, and that do not" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            @number = number
            describe
          end
          def describe = show(@number)
          def number = @number
        end
        class Child < Base
          def initialize(number, level)
            super(number)
            @level = level
          end
          def describe = show(@level)
          def level = @level
        end
        class Alone < Base
          def initialize(level)
            @level = level
          end
          def level = @level
        end
        Base.new(1)
        child = Child.new(2, 3)
        show(child.number)
        show(child.level)
        alone = Alone.new(4)
        show(alone.number)
        show(alone.level)
      RUBY

      it { is_expected.to eq("1\nnil\n2\n3\nnil\n4\n") }
    end
  end
end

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
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def twice(number, &block) = block.call(number) + block.call(number)
      def give(number) = yield(number)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a lambda in a local variable after a return" do
      let(:program_text) { <<~RUBY }
        def run(number)
          return number
          same = ->(value) { value }
          same.call(number)
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a call after a return that hands its block to another method" do
      let(:program_text) { <<~RUBY }
        def hand(number, &block) = twice(number) { |value| block.call(value) }
        def run(number)
          return number
          hand(number) { |value| value }
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a block after a return that calls the block of its method" do
      let(:program_text) { <<~RUBY }
        def run(number, &block)
          return number if 2 < number
          return run(number + 1)
          run(number) { |value| block.call(value) }
        end
        show(run(1))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a lambda after an expression that always raises" do
      let(:program_text) { <<~RUBY }
        def run(number)
          boom
          same = ->(value) { value }
          same.call(number)
        rescue Boom
          4
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a lambda in a branch that never runs" do
      let(:program_text) { <<~RUBY }
        def run(number, other)
          if other
            same = ->(value) { value }
            same.call(other)
          else
            number
          end
        end
        show(run(3, nil))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a lambda after a break and after a next" do
      let(:program_text) { <<~RUBY }
        def run(number)
          while number < 5
            number = number + 1
            next
            first = -> { number }
            first.call
          end
          while true
            break
            second = -> { number }
            second.call
          end
          number
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("5\n") }
    end

    context "with a lambda after a next in a block" do
      let(:program_text) { <<~RUBY }
        def run(number)
          give(number) do |value|
            next value
            same = -> { value }
            same.call
          end
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a block parameter that only code after a return assigns" do
      let(:program_text) { <<~RUBY }
        def run(number, &block)
          return number
          block = -> { 1 }
          block.call
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with an argument from a variable that only code after a next assigns" do
      let(:program_text) { <<~RUBY }
        def pick(number, block) = block ? 1 : number
        def run(number)
          same = nil
          while number < 3
            number = number + pick(1, same)
            next
            same = ->(value) { value }
          end
          number
        end
        show(run(0))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a return of a variable that only code after a raise assigns" do
      let(:program_text) { <<~RUBY }
        def make(number)
          same = nil
          return same if number < 5
          boom
          same = -> { number }
          same
        end
        show(make(3) ? 1 : 2)
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with instance, class and global variables that only code after a raise assigns" do
      let(:program_text) { <<~RUBY }
        class Keeper
          @@shared = nil
          def set
            boom
            @kept = -> { 1 }
            @@shared = -> { 2 }
            $global = -> { 3 }
          end
          def kept = @kept ? 1 : 4
          def shared = @@shared ? 2 : 5
        end
        keeper = Keeper.new
        begin
          keeper.set
        rescue Boom
          show(keeper.kept)
          show(keeper.shared)
          show($global ? 3 : 6)
        end
      RUBY

      it { is_expected.to eq("4\n5\n6\n") }
    end

    context "with a constant after an expression that always raises" do
      let(:program_text) { <<~RUBY }
        begin
          boom
          SAME = ->(value) { value }
          show(SAME.call(1))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with an array of lambdas after a return" do
      let(:program_text) { <<~RUBY }
        def run(number)
          return number
          list = [-> { number }, -> { 2 }]
          list[0]&.call
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a loop after a return that keeps the lambda of its last run" do
      let(:program_text) { <<~RUBY }
        def run(number)
          return number
          last = nil
          while number < 5
            number = number + 1
            now = number
            last = -> { now }
          end
          last&.call
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("3\n") }
    end
  end
end

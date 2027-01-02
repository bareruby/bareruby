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
        Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_answer, returns: nil, parameters: { value: Bool }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class NameError < Exception
      end
      class Boom < Exception
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      def boom = Primitive.raise_exception(Boom)
      def made_block(number)
        show(number)
        -> { number }
      end
      def show_three(first, second, third)
        show(first)
        show(second)
        show(third)
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_answer(bool value) { std::puts(value ? "true" : "false"); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with statements before the value" do
      let(:program_text) { <<~RUBY }
        def run(&block) = show(block_given?(&(show(1); block)))
        run
        run { 2 }
      RUBY

      it { is_expected.to eq("1\nfalse\n1\ntrue\n") }
    end

    context "with a call of a method that makes a block" do
      let(:program_text) { <<~RUBY }
        def run(&) = show(block_given?(&made_block(1)))
        run
        run { 2 }
      RUBY

      it { is_expected.to eq("1\nfalse\n1\ntrue\n") }
    end

    context "without a use of the answer" do
      let(:program_text) { <<~RUBY }
        def run(&block)
          block_given?(&(show(1); block))
          show(2)
        end
        run
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with the answer as a condition" do
      let(:program_text) { <<~RUBY }
        def run(&block)
          if block_given?(&(show(1); block))
            show(2)
          else
            show(3)
          end
        end
        run
        run { 4 }
      RUBY

      it { is_expected.to eq("1\n3\n1\n2\n") }
    end

    context "with the answer on the left of a logical operator" do
      let(:program_text) { <<~RUBY }
        def run(&block) = show(block_given?(&(show(1); block)) && made_block(2).call < 3)
        run
        run { 4 }
      RUBY

      it { is_expected.to eq("1\nfalse\n1\n2\ntrue\n") }
    end

    context "with a value that assigns a variable between two arguments that read it" do
      let(:program_text) { <<~RUBY }
        def run(number) = show_three(number, block_given?(&(number = 2; nil)), number)
        run(1)
      RUBY

      it { is_expected.to eq("1\nfalse\n2\n") }
    end

    context "with a value that assigns the block parameter" do
      let(:program_text) { <<~RUBY }
        def run(number, &block)
          show(block_given?(&(block = number < 1 ? nil : block)))
          show(block_given?)
          show(block ? 1 : 2)
        end
        run(0) { 3 }
      RUBY

      it { is_expected.to eq("true\ntrue\n2\n") }
    end

    context "with a value that always raises" do
      let(:program_text) { <<~RUBY }
        def run(&) = show(block_given?(&(show(1); boom)))
        begin
          run { 2 }
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with a value that raises on one way" do
      let(:program_text) { <<~RUBY }
        def run(number, &block)
          show(block_given?(&(number < 1 ? boom : block)))
        rescue Boom
          show(4)
        end
        run(1) { 2 }
        run(0) { 2 }
      RUBY

      it { is_expected.to eq("true\n4\n") }
    end

    context "with a value that returns on one way" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(block_given?(&(number < 1 ? (return 5) : nil)))
          3
        end
        show(run(0))
        show(run(1))
      RUBY

      it { is_expected.to eq("5\nfalse\n3\n") }
    end

    context "with a value that leaves an iteration inside an ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(number)
          while number < 2
            begin
              number = number + 1
              show(block_given?(&(number < 2 ? (next) : nil)))
            ensure
              show(9)
            end
          end
        end
        run(0)
      RUBY

      it { is_expected.to eq("9\nfalse\n9\n") }
    end

    context "with a constant that has no value yet" do
      let(:program_text) { <<~RUBY }
        def run(&) = show(block_given?(&LATER))
        begin
          run { 1 }
        rescue NameError
          show(4)
        end
        LATER = -> { 2 }
        run { 1 }
      RUBY

      it { is_expected.to eq("4\ntrue\n") }
    end

    context "with a call in a block" do
      let(:program_text) { <<~RUBY }
        def give(number) = yield(number)
        def run(&block) = give(3) { |number| show(block_given?(&(show(number); block))) }
        run
        run { 1 }
      RUBY

      it { is_expected.to eq("3\nfalse\n3\ntrue\n") }
    end

    context "with a call outside a method" do
      let(:program_text) { <<~RUBY }
        show(block_given?(&(show(1); nil)))
      RUBY

      it { is_expected.to eq("1\nfalse\n") }
    end
  end
end

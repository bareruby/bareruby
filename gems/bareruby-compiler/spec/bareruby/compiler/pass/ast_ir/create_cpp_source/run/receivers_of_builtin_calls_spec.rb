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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_answer, returns: nil, parameters: { value: Bool }
      end
      class NilClass
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class ArgumentError < Exception
      end
      class NoMethodError < Exception
      end
      class Boom < Exception
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Box
        def initialize(item)
          show(item)
          @item = item
        end
      end
      def boom = Primitive.raise_exception(Boom)
      def maybe_box(number) = number < 5 ? nil : Box.new(number)
      def maybe_block(number)
        show(number)
        number < 5 ? nil : -> { number }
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

    context "with block_given? called on statements" do
      let(:program_text) { <<~RUBY }
        def run(&)
          return (show(1); self).block_given?
        end
        show(run)
        show(run { 2 })
      RUBY

      it { is_expected.to eq("1\nfalse\n1\ntrue\n") }
    end

    context "with proc called on statements" do
      let(:program_text) { <<~RUBY }
        def made = (show(1); self).proc { 3 }
        show(made.call)
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with lambda called on statements" do
      let(:program_text) { <<~RUBY }
        def made(number) = (show(1); self).lambda { number }
        show(made(3).call)
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "without a use of the values" do
      let(:program_text) { <<~RUBY }
        Box.new(1).block_given?
        Box.new(2).proc { 5 }
        Box.new(3).lambda { 5 }
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with the answer as a condition" do
      let(:program_text) { <<~RUBY }
        def run(&)
          return 2 if Box.new(1).block_given?
          3
        end
        show(run)
        show(run { 4 })
      RUBY

      it { is_expected.to eq("1\n3\n1\n2\n") }
    end

    context "with a Proc as a condition" do
      let(:program_text) { <<~RUBY }
        show(Box.new(1).proc { 2 } ? 3 : 4)
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with the answer on the left of a logical operator" do
      let(:program_text) { <<~RUBY }
        def run(&)
          return Box.new(1).block_given? && (show(2); 3) < 4
        end
        show(run)
        show(run { 5 })
      RUBY

      it { is_expected.to eq("1\nfalse\n1\n2\ntrue\n") }
    end

    context "with a value passed with & to block_given?" do
      let(:program_text) { <<~RUBY }
        def run(&block) = show(Box.new(1).block_given?(&(show(2); block)))
        run { 3 }
      RUBY

      it { is_expected.to eq("1\n2\ntrue\n") }
    end

    context "with a value passed with & to proc" do
      let(:program_text) { <<~RUBY }
        def run(&block) = show(Box.new(1).proc(&(show(2); block)).call)
        run { 3 }
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a value passed with & to proc that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(Box.new(1).proc(&maybe_block(number)).call)
        rescue ArgumentError
          show(2)
        end
        run(4)
        run(6)
      RUBY

      it { is_expected.to eq("1\n4\n2\n1\n6\n6\n") }
    end

    context "with a receiver that assigns a variable between two arguments that read it" do
      let(:program_text) { <<~RUBY }
        def run(number) = show_three(number, (number = 2; self).block_given?, number)
        run(1)
      RUBY

      it { is_expected.to eq("1\nfalse\n2\n") }
    end

    context "with a receiver that assigns the block passed to proc" do
      let(:program_text) { <<~RUBY }
        def run(number, &block) = show((block = -> { 2 } if number < 1; self).proc(&block).call)
        run(0) { 1 }
        run(1) { 1 }
      RUBY

      it { is_expected.to eq("2\n1\n") }
    end

    context "with an argument after proc that assigns the block passed to it" do
      let(:program_text) { <<~RUBY }
        def show_result(made, number)
          show(made.call)
          show(number)
        end
        def run(&block)
          return show_result(proc(&block), (block = -> { 2 }; 3))
        end
        run { 1 }
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a receiver that raises on one way" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show((number < 1 ? boom : self).proc { 2 }.call)
        rescue Boom
          show(3)
        end
        run(0)
        run(1)
      RUBY

      it { is_expected.to eq("3\n2\n") }
    end

    context "with a receiver that returns on one way" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show((number < 1 ? (return 5) : self).block_given?)
          3
        end
        show(run(0))
        show(run(1))
      RUBY

      it { is_expected.to eq("5\nfalse\n3\n") }
    end

    context "with a receiver that leaves an iteration inside an ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(number)
          while number < 2
            begin
              number = number + 1
              show((number < 2 ? (next) : self).lambda { 4 }.call)
            ensure
              show(9)
            end
          end
        end
        run(0)
      RUBY

      it { is_expected.to eq("9\n4\n9\n") }
    end

    context "with a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number, &)
          show(maybe_box(number).proc { number }.call)
          show(maybe_box(number).lambda { 1 }.call)
          return maybe_box(number).block_given?
        end
        show(run(4))
        show(run(6) { 2 })
      RUBY

      it { is_expected.to eq("4\n1\nfalse\n6\n6\n6\n1\n6\ntrue\n") }
    end

    context "with a safe navigation call of block_given?" do
      let(:program_text) { <<~RUBY }
        def run(number, &)
          answer = maybe_box(number)&.block_given?
          return answer ? 1 : 2
        end
        show(run(4) { 3 })
        show(run(6) { 3 })
        show(run(6))
      RUBY

      it { is_expected.to eq("2\n6\n1\n6\n2\n") }
    end

    context "with a safe navigation call of proc" do
      let(:program_text) { <<~RUBY }
        def run(number)
          made = maybe_box(number)&.proc { number }
          show(made ? made.call : 1)
        end
        run(4)
        run(6)
      RUBY

      it { is_expected.to eq("1\n6\n6\n") }
    end

    context "with a safe navigation call that passes a value that may be nil to proc" do
      let(:program_text) { <<~RUBY }
        def run(number, passed)
          made = maybe_box(number)&.proc(&maybe_block(passed))
          show(made ? made.call : 1)
        rescue ArgumentError
          show(2)
        end
        run(4, 3)
        run(6, 3)
        run(6, 7)
      RUBY

      it { is_expected.to eq("1\n6\n3\n2\n6\n7\n7\n") }
    end

    context "when nil has no method for the call" do
      let(:program_text) { <<~RUBY }
        class NilClass
          undef_method :block_given?
        end
        def run(number)
          show(maybe_box(number).block_given?)
        rescue NoMethodError
          show(1)
        end
        run(4)
        run(6)
      RUBY

      it { is_expected.to eq("1\n6\nfalse\n") }
    end

    context "when the class of the receiver defines a method of the same name" do
      let(:program_text) { <<~RUBY }
        class Box
          def proc(&block) = -> { 1 + block.call }
        end
        def run(number) = show(maybe_box(number).proc { number }.call)
        run(4)
        run(6)
      RUBY

      it { is_expected.to eq("4\n6\n7\n") }
    end

    context "with a variable as the receiver" do
      let(:program_text) { <<~RUBY }
        def run(&)
          box = Box.new(1)
          return box.block_given?
        end
        show(run { 2 })
      RUBY

      it { expect(files.fetch("main.cpp")).to include("  return true;\n") }
    end

    context "with a variable that may be nil as the receiver" do
      let(:program_text) { <<~RUBY }
        def run(number, &)
          box = maybe_box(number)
          return box.block_given?
        end
        show(run(4) { 2 })
      RUBY

      it { expect(files.fetch("main.cpp")).to include(";\n  return true;\n}\n") }
    end

    context "with a variable as the receiver of proc" do
      let(:program_text) { <<~RUBY }
        def run(&block)
          box = Box.new(1)
          return box.proc(&(show(2); block)).call
        end
        show(run { 3 })
      RUBY

      it { expect(files.fetch("main.cpp")).not_to include("arg_") }
    end
  end
end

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
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class ArgumentError < Exception
      end
      class Boom < Exception
      end
      class Tool
        def initialize(number, &block)
          @number = number
          @block = block
        end
        def number = @number
        def add(other, &block) = block ? block.call : other
        def +(other, &block) = block ? block.call : other
      end
      def boom = Primitive.raise_exception(Boom)
      def maybe(&block) = block ? block.call : 60
      def give(number) = yield(number)
      def seen(number)
        show(number)
        number
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that calls its block" do
      let(:program_text) { <<~RUBY }
        begin
          show(maybe(&boom) + 1)
        rescue Boom
          show(1)
        end
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with a statement that raises before the block" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        begin
          maybe(&(show(1); boom; five))
        rescue Boom
          show(2)
        end
        show(maybe(&five))
      RUBY

      it { is_expected.to eq("1\n2\n5\n") }
    end

    context "with a receiver and arguments that show a number" do
      let(:program_text) { <<~RUBY }
        def pass(first, second:, &block) = block ? block.call : first + second
        def tool(number) = Tool.new(seen(number))
        begin
          show(pass(seen(1), second: seen(2), &(seen(3); boom)) + seen(9))
        rescue Boom
          show(4)
        end
        begin
          tool(5).add(seen(6), &(seen(7); boom))
        rescue Boom
          show(8)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n5\n6\n7\n8\n") }
    end

    context "with a method that yields" do
      let(:program_text) { <<~RUBY }
        begin
          show(give(seen(1), &(show(2); boom)))
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a method that takes no block" do
      let(:program_text) { <<~RUBY }
        def ignore = 40
        begin
          show(ignore(&(show(1); boom)))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with new" do
      let(:program_text) { <<~RUBY }
        begin
          show(Tool.new(seen(1), &(show(2); boom)).number)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with super" do
      let(:program_text) { <<~RUBY }
        class Wide < Tool
          def add(other) = super(seen(other), &(show(2); boom)) + 1
        end
        begin
          show(Wide.new(0).add(1))
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with Proc#call" do
      let(:program_text) { <<~RUBY }
        double = ->(number) { number + number }
        begin
          show(double.call(seen(1), &(show(2); boom)))
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with an operator" do
      let(:program_text) { <<~RUBY }
        begin
          show(Tool.new(0).+(seen(1), &(show(2); boom)))
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with safe navigation on a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        def add_to(tool)
          value = tool&.add(seen(1), &(show(2); boom))
          show(value ? 9 : 4)
        rescue Boom
          show(3)
        end
        def run(number) = add_to(number < 1 ? nil : Tool.new(0))
        run(1)
        run(0)
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end

    context "with safe navigation to a method that rejects the arguments" do
      let(:program_text) { <<~RUBY }
        def number_of(tool, block)
          tool&.number(seen(1), &(show(2); block))
          show(4)
        rescue ArgumentError
          show(3)
        end
        def stop(tool)
          tool&.number(seen(5), &(show(6); boom))
          show(8)
        rescue ArgumentError
          show(9)
        rescue Boom
          show(7)
        end
        def run(number)
          tool = number < 1 ? nil : Tool.new(0)
          number_of(tool, -> { 5 })
          stop(tool)
        end
        run(1)
        run(0)
      RUBY

      it { is_expected.to eq("1\n2\n3\n5\n6\n7\n4\n8\n") }
    end

    context "with a receiver that may be nil when NilClass has the method too" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def add(other, &block) = 50
        end
        def add_to(tool)
          show(tool.add(seen(1), &(show(2); boom)))
        rescue Boom
          show(3)
        end
        def run(number) = add_to(number < 1 ? nil : Tool.new(0))
        run(1)
        run(0)
      RUBY

      it { is_expected.to eq("1\n2\n3\n1\n2\n3\n") }
    end

    context "with a block argument that always returns or raises" do
      let(:program_text) { <<~RUBY }
        def leave(number)
          maybe(&(if number < 1 then return 5 else boom end))
          show(9)
        end
        begin
          show(leave(0))
          leave(1)
        rescue Boom
          show(6)
        end
      RUBY

      it { is_expected.to eq("5\n6\n") }
    end

    context "with block arguments that always go to the next run of a loop or end it" do
      let(:program_text) { <<~RUBY }
        number = 0
        while number < 5
          number = number + 1
          maybe(&(show(number); if number < 2 then next else boom end)) if number < 2
          maybe(&(if number < 3 then break else boom end))
          show(9)
        end
        show(number + 5)
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with a call in an ensure clause" do
      let(:program_text) { <<~RUBY }
        begin
          begin
            show(1)
          ensure
            maybe(&(show(2); boom))
          end
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end
  end
end

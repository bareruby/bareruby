# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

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
      Primitive.native_def :nan, function: :nan, returns: Float, parameters: {}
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
      Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
    end
    class Float
      def up_to_shown = self..say(4)
    end
    class Range
      def end = @end
    end
    class Exception
    end
    class StandardError < Exception
    end
    class ArgumentError < StandardError
    end
    class Meter
      attr_reader :limit
      def initialize(limit) = @limit = limit
      def raise_limit = @limit = 8
      def turn(flag) = flag ? turn(false) : 5
    end
    def low(number)
      number < 2 ? 1.5 : nan
    end
    def low_if_small(number)
      raise(StandardError) if number < 1
      low(number)
    end
    def low_or_nil(number)
      number < 1 ? nil : low_if_small(number)
    end
    def say(number)
      show(number)
      number
    end
    def small(number)
      raise(StandardError) if number < 1
      number
    end
    def give(number) = yield(number)
  RUBY

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      #include <limits>
      float BareRuby::Object::nan() { return std::numeric_limits<float>::quiet_NaN(); }
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an end after an end that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..say(4)).end)
        rescue ArgumentError
          show(9)
        end
        run(0)
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n4\n4\n4\n4\n9\n") }
    end

    context "with an end after self" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(low(number).up_to_shown.end)
        rescue ArgumentError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n4\n4\n9\n") }
    end

    context "with an end after an end that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(((begin; low_or_nil(number); rescue StandardError; 2.5; end)...say(4)).end)
        rescue ArgumentError
          show(9)
        end
        run(0)
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n4\n4\n4\n4\n9\n") }
    end

    context "with an end that assigns a variable that the rescue clause reads" do
      let(:program_text) { <<~RUBY }
        def run(number)
          kept = 1
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..(kept = 4)).end)
        rescue ArgumentError
          show(kept)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n4\n") }
    end

    context "with an end that calls a method that assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        def run(meter, number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..meter.raise_limit).end)
        rescue ArgumentError
          show(meter.limit)
        end
        run(Meter.new(3), 1)
        run(Meter.new(3), 2)
      RUBY

      it { is_expected.to eq("8\n8\n") }
    end

    context "with an end that raises another exception" do
      let(:program_text) { <<~RUBY }
        def run(number, other)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..small(other)).end)
        rescue ArgumentError
          show(9)
        rescue StandardError
          show(7)
        end
        run(2, 0)
        run(2, 3)
      RUBY

      it { is_expected.to eq("7\n9\n") }
    end

    context "with an exception whose initialize shows a number" do
      let(:program_text) { <<~RUBY }
        class ArgumentError
          def initialize(message = nil) = show(5)
        end
        def run(number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..say(4)).end)
        rescue ArgumentError
          show(9)
        end
        run(2)
      RUBY

      it { is_expected.to eq("4\n5\n9\n") }
    end

    context "with an end that calls a method that calls itself" do
      let(:program_text) { <<~RUBY }
        def run(meter, number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..meter.turn(true)).end)
        rescue ArgumentError
          show(9)
        end
        run(Meter.new(3), 1)
        run(Meter.new(3), 2)
      RUBY

      it { is_expected.to eq("5\n9\n") }
    end
  end

  describe "#run for an end that does nothing else" do
    subject(:main_source) { files.fetch("main.cpp") }

    context "with an attribute" do
      let(:program_text) { <<~RUBY }
        def run(meter, number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..meter.limit).end)
        end
        run(Meter.new(3), 1)
      RUBY

      it { is_expected.to match(/Range_\d+\{arg_\d+, ::BareRuby::aot::limit_\d+\(meter_\d+\), false\}/) }
    end

    context "with a condition" do
      let(:program_text) { <<~RUBY }
        def run(flag, number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..(flag ? 3 : 4)).end)
        end
        run(true, 1)
        run(false, 1)
      RUBY

      it { is_expected.to match(/Range_\d+\{arg_\d+, \(flag_\d+ \? 3 : 4\), false\}/) }
    end

    context "with an expanded block" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(((begin; low_if_small(number); rescue StandardError; 2.5; end)..give(3) { |value| value }).end)
        end
        run(1)
      RUBY

      it { is_expected.to match(/Range_\d+\{arg_\d+, \(.*value_\d+\)\), false\}/) }
    end
  end
end

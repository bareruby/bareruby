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
        def initialize(item) = @item = item
        def add(number, other) = @item + number + other
        def pick(low:, high:) = low + high
        def give(number, &block) = block.call(number)
      end
      def box(number) = number < 2 ? Box.new(3) : nil
      def say(number)
        show(number)
        number
      end
      def small(number)
        raise(StandardError) if number < 2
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

    context "with an argument after an argument that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          box = box(number)
          show(box.add((begin; small(number); rescue StandardError; 7; end), say(4)))
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n14\n4\n9\n") }
    end

    context "with a keyword argument after a keyword argument that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          box = box(number)
          show(box.pick(low: (begin; small(number); rescue StandardError; 7; end), high: say(4)))
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n11\n4\n9\n") }
    end

    context "with a block argument after an argument that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          box = box(number)
          add = ->(value) { value + 1 }
          show(box.give((begin; small(number); rescue StandardError; 7; end), &(show(4); add)))
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n8\n4\n9\n") }
    end

    context "with an argument after a receiver that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          box = box(number)
          show((begin; small(number); box; rescue StandardError; box; end).add(1, say(4)))
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n8\n4\n9\n") }
    end

    context "with an argument that assigns a variable after an argument that rescues an exception" do
      let(:program_text) { <<~RUBY }
        def run(number)
          box = box(number)
          add = 0
          show(box.add((begin; small(number); rescue StandardError; 7; end), (add = say(4))) + add)
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n18\n4\n9\n") }
    end

    context "with a block parameter as the receiver" do
      let(:program_text) { <<~RUBY }
        def pass(&block) = block.call(say(4))
        def run(number)
          add = nil
          add = ->(value) { value + 1 } if number < 2
          show(pass(&add))
        rescue NoMethodError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n5\n4\n9\n") }
    end
  end
end

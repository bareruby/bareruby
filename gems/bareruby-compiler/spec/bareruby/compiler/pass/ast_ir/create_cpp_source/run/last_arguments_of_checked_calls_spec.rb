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
      Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
    end
    class Class
      def new(...) = Primitive.new_instance(...)
    end
    class Bool
    end
    class Exception
    end
    class StandardError < Exception
    end
    class TypeError < StandardError
    end
    class LimitError < StandardError
      attr_reader :number
      def initialize(text) = @number = 6
    end
    class Box
      attr_accessor :item
      def initialize(item) = @item = item
    end
    class NilClass
      def item=(value)
        show(value)
      end
      def add(number, other) = 5
      def weigh(number) = 5
    end
    class Integer
      Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, number: Int, other: Int }
      Primitive.native_def :weigh, function: :weigh, returns: Int, parameters: { self: Int, number: Int }
      Primitive.native_def :[]=, function: :store, returns: nil, parameters: { self: Int, index: Int, value: Int }
      Primitive.native_def :pick, function: :pick, returns: Int, parameters: { self: Int, number: Int, other: Int }
      Primitive.native_def :pick, function: :pick_other, returns: Int, parameters: { self: Int, number: nil, other: Int }
      Primitive.native_def :pick, function: :pick_number, returns: Int, parameters: { self: Int, number: Int, other: nil }
      Primitive.native_def :pick, function: :pick_none, returns: Int, parameters: { self: Int, number: nil, other: nil }
    end
    def say(number)
      show(number)
      number
    end
    def say_text(number)
      show(number)
      "text"
    end
    def some(number) = number < 2 ? nil : number
    def some_after(number)
      show(number)
      some(number)
    end
    def some_box(number) = number < 2 ? nil : Box.new(number)
  RUBY

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      int32_t BareRuby::Integer::add(int32_t value, int32_t number, int32_t other) { return value + number + other; }
      int32_t BareRuby::Integer::weigh(int32_t value, int32_t number) { return value + number; }
      void BareRuby::Integer::store(int32_t value, int32_t index, int32_t stored) { std::printf("%d\\n", value + index + stored); }
      int32_t BareRuby::Integer::pick(int32_t value, int32_t number, int32_t other) { return value + number + other; }
      int32_t BareRuby::Integer::pick_other(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::pick_number(int32_t value, int32_t number) { return value + number; }
      int32_t BareRuby::Integer::pick_none(int32_t value) { return value; }
    CPP

    context "with an argument after an argument that is nil and that no native method takes" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(10.add((begin; some(number); ensure; show(3); end), say(4)))
        rescue TypeError
          show(9)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n4\n9\n3\n4\n16\n") }
    end

    context "with a message after a class that is nil" do
      let(:program_text) { <<~RUBY }
        def run(flag)
          Primitive.raise_exception((begin; flag ? LimitError : nil; ensure; show(3); end), say_text(4))
        rescue TypeError
          show(9)
        rescue LimitError => error
          show(error.number)
        end
        run(true)
        run(false)
      RUBY

      it { is_expected.to eq("3\n4\n6\n3\n4\n9\n") }
    end

    context "with an argument that may be nil after another argument that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number, other)
          show(10.pick((begin; some(number); ensure; show(3); end), some_after(other)))
        end
        run(2, 2)
        run(1, 2)
        run(2, 1)
      RUBY

      it { is_expected.to eq("3\n2\n14\n3\n2\n12\n3\n1\n12\n") }
    end

    context "with an argument that may be nil after a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show((begin; some(number); ensure; show(3); end).weigh(some_after(2)))
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n2\n5\n3\n2\n4\n") }
    end

    context "with the value of an assignment to an element after an index that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show((10[(begin; some(number); ensure; show(3); end)] = say(4)))
        rescue TypeError
          show(9)
        end
        run(2)
        run(1)
      RUBY

      it { is_expected.to eq("3\n4\n16\n4\n3\n4\n9\n") }
    end

    context "with the value of an assignment to an attribute of a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(((begin; some_box(number); ensure; show(3); end).item = say(4)))
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n4\n4\n4\n3\n4\n4\n") }
    end
  end

  describe "#run for an argument that needs no temporary" do
    subject(:main_source) { files.fetch("main.cpp") }

    context "with an argument that does nothing else" do
      let(:program_text) { <<~RUBY }
        def run(flag, number)
          show(10.add((begin; some(number); ensure; show(3); end), (flag ? 4 : 5)))
        end
        run(true, 2)
        run(false, 2)
      RUBY

      it { is_expected.to match(/Integer::add\(10, arg_\d+\.value, \(flag_\d+ \? 4 : 5\)\)/) }
    end

    context "with a native method for every argument that is nil" do
      let(:program_text) { <<~RUBY }
        def run(number)
          show(10.pick((begin; some(number); ensure; show(3); end), say(4)))
        end
        run(2)
      RUBY

      it { is_expected.to match(/Integer::pick_other\(10, ::BareRuby::aot::say_\d+\(self_\d+, 4\)\)/) }
    end

    context "with an assignment to an attribute whose value nothing uses" do
      let(:program_text) { <<~RUBY }
        def run(number)
          (begin; some_box(number); ensure; show(3); end).item = say(4)
          show(1)
        end
        run(2)
      RUBY

      it { is_expected.to match(/::item_set_\d+\(arg_\d+, ::BareRuby::aot::say_\d+\(self_\d+, 4\)\)/) }
    end
  end
end

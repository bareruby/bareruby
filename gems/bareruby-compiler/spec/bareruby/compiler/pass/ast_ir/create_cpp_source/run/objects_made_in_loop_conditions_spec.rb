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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
      end
      class Label
        attr_accessor :text
      end
      def name(n) = "m#{n}"
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a while loop in a method that keeps the string" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while ($label.text = "m#{i}") && i < 3
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with an until loop in a method that keeps the string" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          until ($label.text = "m#{i}") && i == 3
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a loop at the top level that keeps the string" do
      let(:program_text) { <<~'RUBY' }
        i = 0
        while (@kept = "m#{i}") && i < 3
          show(@kept)
          i = i + 1
        end
        show(@kept)
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a loop that keeps the string of an earlier run in another object" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        $other = Label.new
        $other.text = "none"
        def run
          i = 0
          while ($label.text = "m#{i}") && i < 4
            $other.text = $label.text if i == 1
            i = i + 1
          end
        end
        run
        show($other.text)
        show($label.text)
      RUBY

      it { is_expected.to eq("m1\nm4\n") }
    end

    context "with a loop that another loop runs again" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while i < 2
            j = 0
            while ($label.text = "m#{i}#{j}") && j < 2
              show($label.text)
              j = j + 1
            end
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m00\nm01\nm02\nm10\nm11\nm12\nm12\n") }
    end

    context "with a loop that never runs its body and that another loop runs again" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while i < 3
            while ($label.text = "m#{i}"; false)
              show("body")
            end
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm2\n") }
    end

    context "with a loop that a retry runs again" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          begin
            j = 0
            while ($label.text = "m#{i}#{j}") && j < 2
              j = j + 1
            end
            show($label.text)
            i = i + 1
            Primitive.raise_exception(ReadError) if i < 3
          rescue ReadError
            retry
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m02\nm12\nm22\nm22\n") }
    end

    context "with a break after the string in the condition" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while ($label.text = "m#{i}"; break if i == 3; true)
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a next after the string in the condition" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          until ($label.text = "m#{i}"; next if (i = i + 1) == 2; i == 5)
            show($label.text)
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm2\nm3\nm4\n") }
    end

    context "with a return after the string in the condition" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while ($label.text = "m#{i}"; return if i == 2; true)
            show($label.text)
            i = i + 1
          end
        end
        run
        show($label.text)
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\n") }
    end

    context "with an exception after the string in the condition" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while i < 2
            begin
              j = 0
              while ($label.text = "m#{i}#{j}"; Primitive.raise_exception(ReadError) if j == 1; true)
                show($label.text)
                j = j + 1
              end
            rescue ReadError
              show($label.text)
            end
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m00\nm01\nm10\nm11\nm11\n") }
    end

    context "with a method that the condition calls and that keeps the string" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def keep(text)
          $label.text = text
        end
        def run
          i = 0
          while keep("m#{i}") && i < 3
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a block that the condition runs and that makes the string" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def with(n) = yield(n)
        def run
          i = 0
          while ($label.text = with(i) { |k| "m#{k}" }) && i < 3
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a loop that keeps the string in an array" do
      let(:program_text) { <<~'RUBY' }
        $texts = ["a", "b"]
        def run
          i = 0
          while ($texts[0] = "m#{i}") && i < 3
            show($texts[0])
            i = i + 1
          end
          show($texts[0])
          show($texts[1])
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\nb\n") }
    end

    context "with a loop that keeps a lambda and the string that it reads" do
      let(:program_text) { <<~'RUBY' }
        $reader = -> { "none" }
        def run
          i = 0
          while (text = "m#{i}"; $reader = -> { "#{text}!" }; i < 3)
            show($reader.call)
            i = i + 1
          end
          show($reader.call)
        end
        run
      RUBY

      it { is_expected.to eq("m0!\nm1!\nm2!\nm3!\n") }
    end

    context "with a loop that keeps a new instance and the string in it" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run
          i = 0
          while ($label = Label.new; $label.text = "m#{i}"; i < 3)
            show($label.text)
            i = i + 1
          end
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("m0\nm1\nm2\nm3\n") }
    end

    context "with a condition that makes an array" do
      let(:program_text) { <<~RUBY }
        $numbers = [7]
        def run
          i = 0
          while ($numbers = [i]) && i < 3
            show($numbers[0].to_s)
            i = i + 1
          end
          show($numbers[0].to_s)
        end
        run
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a condition that makes a range" do
      let(:program_text) { <<~RUBY }
        class Range
          def start = @begin
        end
        $range = (0..5)
        def run
          i = 0
          while ($range = (i..5)) && i < 3
            show($range.start.to_s)
            i = i + 1
          end
          show($range.start.to_s)
        end
        run
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a condition that makes an instance that refers to the one before it" do
      let(:program_text) { <<~RUBY }
        class Node
          attr_reader :number, :below
          def initialize(number, below)
            @number = number
            @below = below
          end
        end
        def run
          i = 0
          top = nil
          while (top = Node.new(i, top)) && i < 3
            i = i + 1
          end
          node = top
          while node
            show(node.number.to_s)
            node = node.below
          end
        end
        run
      RUBY

      it { is_expected.to eq("3\n2\n1\n0\n") }
    end

    context "with a condition that calls a method that makes a lambda" do
      let(:program_text) { <<~'RUBY' }
        def reader(n)
          text = name(n)
          -> { "#{text}!" }
        end
        $reader = -> { "none" }
        def run
          i = 0
          while ($reader = reader(i)) && i < 3
            show($reader.call)
            i = i + 1
          end
          show($reader.call)
        end
        run
      RUBY

      it { is_expected.to eq("m0!\nm1!\nm2!\nm3!\n") }
    end
  end
end

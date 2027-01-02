# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    # A read of an object that has ended often gives the right output, so the program checks its own memory.
    subject(:output) { program_output({ **files, "native.cpp" => native_text }, "-fsanitize=address") }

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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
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
      def fail_read = Primitive.raise_exception(ReadError)
      $label = Label.new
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

    context "with a condition of the outer loop that assigns the variable in every run" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          $label.text = x
          i = 0
          until (x = "e#{i}"; 2 < i)
            i = i + 1
            j = 0
            until 1 < j
              j = j + 1
              x = "m#{j}" if i == 1
            end
          end
          show(x)
        end
        run
      RUBY

      it { is_expected.to eq("e3\n") }
    end

    context "with loops at the top level" do
      let(:program_text) { <<~'RUBY' }
        i = 0
        until (x = "e#{i}"; 2 < i)
          $label.text = x
          i = i + 1
          j = 0
          until 1 < j
            j = j + 1
            x = "m#{j}"
          end
        end
        show(x)
      RUBY

      it { is_expected.to eq("e3\n") }
    end

    context "with arrays" do
      let(:program_text) { <<~'RUBY' }
        $kept = ["k"]
        def run
          x = ["x"]
          i = 0
          until (x = ["e#{i}"]; 2 < i)
            i = i + 1
            j = 0
            while j < 2
              j = j + 1
              x = ["m#{j}"]
              $kept = x
            end
          end
          show(x[0])
          show($kept[0])
        end
        run
      RUBY

      it { is_expected.to eq("e3\nm2\n") }
    end

    context "with a next after the inner loop" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          i = 0
          until (x = "e#{i}"; 2 < i)
            $label.text = x
            i = i + 1
            j = 0
            while j < 2
              j = j + 1
              x = "m#{j}"
            end
            next if i == 1
            show("n#{i}")
          end
          show(x)
        end
        run
      RUBY

      it { is_expected.to eq("n2\nn3\ne3\n") }
    end

    context "with a return through an ensure clause after the inner loop" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          i = 0
          begin
            until (x = "e#{i}"; 2 < i)
              $label.text = x
              i = i + 1
              j = 0
              while j < 2
                j = j + 1
                x = "m#{j}"
              end
              return if i == 1
            end
            show(x)
          ensure
            show("ensure")
          end
        end
        run
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\ne0\n") }
    end

    context "with an exception after the inner loop" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          i = 0
          until (x = "e#{i}"; 2 < i)
            $label.text = x
            i = i + 1
            j = 0
            while j < 2
              j = j + 1
              x = "m#{j}"
            end
            fail_read if i == 1
          end
          show(x)
        end
        begin
          run
        rescue ReadError
          show($label.text)
        end
      RUBY

      it { is_expected.to eq("e0\n") }
    end

    context "with a retry after the inner loop" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          i = 0
          begin
            x = "e#{i}"
            i = i + 1
            $label.text = x
            fail_read if i < 3
          rescue ReadError
            j = 0
            while j < 2
              j = j + 1
              x = "m#{j}"
            end
            retry
          end
          show(x)
        end
        run
      RUBY

      it { is_expected.to eq("e2\n") }
    end

    context "with a break that gives its value to the variable" do
      let(:program_text) { <<~'RUBY' }
        def run
          x = "x"
          i = 0
          until (x = "e#{i}"; 1 < i)
            $label.text = x
            i = i + 1
            j = 0
            x = while true
              j = j + 1
              x = "m#{j}"
              break "b#{j}" if j == 2
            end
            show(x)
          end
          show(x)
        end
        run
      RUBY

      it { is_expected.to eq("b2\nb2\ne2\n") }
    end
  end
end

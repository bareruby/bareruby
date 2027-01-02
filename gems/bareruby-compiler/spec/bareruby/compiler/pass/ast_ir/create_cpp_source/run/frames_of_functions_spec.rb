# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:frames) { files.fetch("main.cpp").scan(/::BareRuby::moving::Frame frame_\w+(.*);/).flatten }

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
    let(:output) { program_output({ **files, "native.cpp" => native_text }) }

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
      class TextError < StandardError
        attr_accessor :text
        def initialize(text) = @text = text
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

    context "with a method that stores strings in an object of its caller and a method that makes the strings" do
      let(:program_text) { <<~RUBY }
        $label = Label.new
        def run
          i = 0
          while i < 3
            $label.text = name(i)
            show($label.text)
            i = i + 1
          end
          nil
        end
        run
        show($label.text)
      RUBY

      it { is_expected.to eq(["{}"]) }
      it { expect(output).to eq("m0\nm1\nm2\nm2\n") }
    end

    context "with a method that stores a string in an object of its own" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def make(n)
          label = Label.new
          label.text = name(n)
          show(label.text)
          "k#{n}"
        end
        $label.text = make(1)
        show($label.text)
        $label.text = make(2)
        show($label.text)
      RUBY

      it { is_expected.to eq(["{&region_28}"]) }
      it { expect(output).to eq("m1\nk1\nm2\nk2\n") }
    end

    context "with a method that stores strings in the exception that it raises" do
      let(:program_text) { <<~RUBY }
        $label = Label.new
        def run
          error = TextError.new("a")
          i = 0
          while i < 2
            i = i + 1
            error.text = name(i)
            $label.text = name(i + 2)
          end
          Primitive.raise_exception(error)
        end
        begin
          run
        rescue TextError => e
          show(e.text)
        end
        show($label.text)
      RUBY

      it { is_expected.to eq(["{::BareRuby::exception_top}"]) }
      it { expect(output).to eq("m2\nm4\n") }
    end

    context "with a method that raises an exception that keeps no moved object" do
      let(:program_text) { <<~RUBY }
        class ReadError < StandardError
        end
        $label = Label.new
        def run(n)
          $label.text = name(n)
          Primitive.raise_exception(ReadError) if n == 2
          show($label.text)
        rescue ReadError
          show("rescued")
        end
        run(1)
        run(2)
        show($label.text)
      RUBY

      it { is_expected.to eq(["{}"]) }
      it { expect(output).to eq("m1\nrescued\nm2\n") }
    end

    context "with the size of a frame that owns no object" do
      let(:program_text) { <<~RUBY }
        $label = Label.new
        def run(n) = $label.text = name(n)
        run(1)
        show($label.text)
      RUBY
      let(:output) { program_output({ **files, "native.cpp" => native_text, "size.cpp" => size_text }) }
      let(:size_text) { <<~CPP }
        #include "moving.hpp"
        static_assert(sizeof(BareRuby::moving::Frame<>) == sizeof(void*));
      CPP

      it { expect(output).to eq("m1\n") }
    end
  end
end

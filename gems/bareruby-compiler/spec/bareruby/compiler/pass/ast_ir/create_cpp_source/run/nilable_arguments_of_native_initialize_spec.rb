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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Integer
      end
      class Float
      end
      class Bool
      end
      class Symbol
      end
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class TypeError < StandardError
      end
      class Label
        attr_accessor :text
      end
      class TextError < StandardError
        attr_accessor :kept
        Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { text: String }
      end
      class NoteError < StandardError
        Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { text: String }
        Primitive.native_def :initialize, function: :initialize_nil, returns: nil, parameters: { text: nil }
      end
      class Reading
        Primitive.native_def :initialize, function: :initialize_int, returns: nil, parameters: { value: Int }
        Primitive.native_def :initialize, function: :initialize_float, returns: nil, parameters: { value: Float }
        Primitive.native_def :initialize, function: :initialize_bool, returns: nil, parameters: { value: Bool }
        Primitive.native_def :initialize, function: :initialize_symbol, returns: nil, parameters: { value: Symbol }
      end
      class Pair
        Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { number: Int, text: String }
        Primitive.native_def :initialize, function: :initialize_nil, returns: nil, parameters: { number: Int, text: nil }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      void BareRuby::TextError::initialize(BareRuby::String* text) {
        std::printf("text ");
        BareRuby::Object::show(text);
      }
      void BareRuby::NoteError::initialize(BareRuby::String* text) {
        std::printf("note ");
        BareRuby::Object::show(text);
      }
      void BareRuby::NoteError::initialize_nil() { std::printf("note nil\\n"); }
      void BareRuby::Reading::initialize_int(int32_t value) { std::printf("int %d\\n", static_cast<int>(value)); }
      void BareRuby::Reading::initialize_float(float value) { std::printf("float %g\\n", value); }
      void BareRuby::Reading::initialize_bool(bool value) { std::printf("bool %d\\n", value); }
      void BareRuby::Reading::initialize_symbol(uint32_t value) { std::printf("symbol\\n"); }
      void BareRuby::Pair::initialize(int32_t number, BareRuby::String* text) {
        std::printf("pair %d ", static_cast<int>(number));
        BareRuby::Object::show(text);
      }
      void BareRuby::Pair::initialize_nil(int32_t number) { std::printf("pair %d nil\\n", static_cast<int>(number)); }
    CPP

    context "with a new of a class with a text that may be nil" do
      let(:program_text) { <<~RUBY }
        def try(text)
          TextError.new(text)
          show("created")
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label.text)
        label.text = "first"
        try(label.text)
      RUBY

      it { is_expected.to eq("type error\ntext first\ncreated\n") }
    end

    context "with a raise of a class with a text that may be nil" do
      let(:program_text) { <<~RUBY }
        def try(text)
          Primitive.raise_exception(TextError, text)
        rescue TextError
          show("text error")
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label.text)
        label.text = "first"
        try(label.text)
      RUBY

      it { is_expected.to eq("type error\ntext first\ntext error\n") }
    end

    context "with a new of a class whose native initialize also takes nil" do
      let(:program_text) { <<~RUBY }
        label = Label.new
        NoteError.new(label.text)
        label.text = "first"
        NoteError.new(label.text)
      RUBY

      it { is_expected.to eq("note nil\nnote first\n") }
    end

    context "with a raise of a class whose native initialize also takes nil" do
      let(:program_text) { <<~RUBY }
        def try(text)
          Primitive.raise_exception(NoteError, text)
        rescue NoteError
          show("note error")
        end
        label = Label.new
        try(label.text)
        label.text = "first"
        try(label.text)
      RUBY

      it { is_expected.to eq("note nil\nnote error\nnote first\nnote error\n") }
    end

    context "with a raise of a class that may be nil with a text that may be nil" do
      let(:program_text) { <<~RUBY }
        def try(text, known)
          Primitive.raise_exception(known ? TextError : nil, text)
        rescue TextError
          show("text error")
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label.text, true)
        label.text = "first"
        try(label.text, false)
        try(label.text, true)
      RUBY

      it { is_expected.to eq("type error\ntype error\ntext first\ntext error\n") }
    end

    context "with news of a class with 0, 0.0, false and a symbol that may be nil" do
      let(:program_text) { <<~RUBY }
        def try(value)
          Reading.new(value)
        rescue TypeError
          show("type error")
        end
        def try_all(known)
          try(known ? 0 : nil)
          try(known ? 0.0 : nil)
          try(known ? false : nil)
          try(known ? :a : nil)
        end
        try_all(true)
        try_all(false)
      RUBY

      let(:expected_text) { <<~TEXT }
        int 0
        float 0
        bool 0
        symbol
        type error
        type error
        type error
        type error
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a new of a class with two arguments that may be nil and a native row for one nil" do
      let(:program_text) { <<~RUBY }
        def try(number, text)
          Pair.new(number, text)
        rescue TypeError
          show("type error")
        end
        def try_all(known)
          try(1, known ? "a" : nil)
          try(known ? 1 : nil, "a")
          try(known ? 1 : nil, known ? nil : "a")
        end
        try_all(true)
        try_all(false)
      RUBY

      it { is_expected.to eq("pair 1 a\npair 1 a\npair 1 nil\npair 1 nil\ntype error\ntype error\n") }
    end

    context "with a new of a class with the value of a method that may return nil" do
      let(:program_text) { <<~RUBY }
        class TextError
          def self.new(label) = Primitive.new_instance(label.take)
        end
        class Label
          def take
            show("take")
            @text
          end
        end
        def try(label)
          TextError.new(label)
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label)
        label.text = "first"
        try(label)
      RUBY

      it { is_expected.to eq("take\ntype error\ntake\ntext first\n") }
    end

    context "with a loop that replaces an object with a new whose text comes from that object" do
      let(:program_text) { <<~RUBY }
        label = Label.new
        label.text = "first"
        error = TextError.new(label.text)
        error.kept = label.text
        again = true
        while again
          again = error.kept ? true : false
          begin
            error = TextError.new(error.kept)
          rescue TypeError
            show("type error")
          end
        end
      RUBY

      it { is_expected.to eq("text first\ntext first\ntype error\n") }
    end
  end
end

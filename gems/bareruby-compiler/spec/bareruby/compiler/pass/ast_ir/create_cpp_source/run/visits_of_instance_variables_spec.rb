# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:visits) { files.fetch("main.cpp").scan(/::BareRuby::moving::visit\((\w+\.\w+)\);/).flatten }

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
    let(:output) { program_output({ **files, "native.cpp" => "#{native_text}#{program_native_text}" }) }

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
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Label
        attr_reader :text
        def initialize(text) = @text = text
      end
      def label(n) = Label.new("m#{n}")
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
    let(:program_native_text) { "" }

    context "with a loop that reads the instance that it stores in an instance variable" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def run
            i = 0
            while i < 3
              l = label(i)
              @label = l
              show(@label.text)
              i = i + 1
            end
            show(@label.text)
          end
        end
        Keeper.new.run
      RUBY

      it { is_expected.to match(["object.label", "object.text"]) }
      it { expect(output).to eq("m0\nm1\nm2\nm2\n") }
    end

    context "with a loop that reads an array of a variable that also takes an array with a nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def run
            i = 0
            while i < 3
              @labels = i == 1 ? [nil, label(5)] : [label(i), label(i + 7)]
              show(@labels[1].text) if @labels[1]
              i = i + 1
            end
            label = @labels[0]
            show(label.text) if label
          end
        end
        Keeper.new.run
      RUBY

      it { is_expected.to match(["object.labels", "object.text"]) }
      it { expect(output).to eq("m7\nm5\nm9\nm2\n") }
    end

    context "with a loop of the program that reads the instance that it stores in an instance variable" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          l = label(i)
          @label = l
          show(@label.text)
          i = i + 1
        end
        show(@label.text)
      RUBY

      it { is_expected.to match(["object.label", "object.text", "main_object.label"]) }
      it { expect(output).to eq("m0\nm1\nm2\nm2\n") }
    end

    context "with an instance variable that belongs to the struct of the superclass" do
      let(:program_native_text) { "void BareRuby::Base::touch(BareRuby::aot::Base*) {}\n" }
      let(:program_text) { <<~RUBY }
        class Base
          Primitive.native_def :touch, function: :touch, returns: nil, parameters: { self: Base }
          def keep(label) = @label = label
        end
        class Child < Base
          def run
            i = 0
            while i < 3
              keep(label(i))
              show(@label.text) if @label
              i = i + 1
            end
            show(@label.text) if @label
          end
        end
        Child.new.run
      RUBY

      it { is_expected.to match(["object.label", "object.text"]) }
      it { expect(output).to eq("m0\nm1\nm2\nm2\n") }
    end

    context "with an instance variable whose name the main object gives to a number" do
      let(:program_native_text) { "void BareRuby::Object::touch(BareRuby::aot::Object*) {}\n" }
      let(:program_text) { <<~RUBY }
        class Object
          Primitive.native_def :touch, function: :touch, returns: nil, parameters: { self: Object }
        end
        class Keeper
          def run
            i = 0
            while i < 3
              l = label(i)
              @label = l
              show(@label.text)
              i = i + 1
            end
            show(@label.text)
          end
        end
        @label = 7
        Keeper.new.run
        show(@label.to_s)
      RUBY

      it { is_expected.to match(["object.label", "object.text"]) }
      it { expect(output).to eq("m0\nm1\nm2\nm2\n7\n") }
    end
  end
end

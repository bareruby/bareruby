# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/contents_of_strings_in_exceptions", __dir__) }
    let(:source) { "#{core_text}#{program_text}" }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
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
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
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
      class LabelError < StandardError
        attr_reader :label
        def initialize(label) = @label = label
      end
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      def name(n) = "m#{n}"
      def fail(n) = Primitive.raise_exception(ReadError, "read #{n} failed")
      def fail_with(label)
        begin
          fail(9)
        rescue ReadError => e
          show(e.text)
          show(label.text)
        end
        Primitive.raise_exception(LabelError.new(label))
      end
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
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that raises a string and a method that shows one" do
      let(:fixture) { "method_that_raises_string_and_method_that_shows_one" }
      let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }

      it { expect(files.fetch("main.cpp")).to eq(expected_source) }
      it { is_expected.to eq("m4\nm5\n") }
    end

    context "with a method that stores a string after it created an exception" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          error = ReadError.new("x")
          label.text = name(n)
          Primitive.raise_exception(error) if n < 0
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a loop that stores a string after it created an exception" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          i = 3
          while i < n
            i = i + 1
            error = ReadError.new("x")
            label.text = name(i)
            Primitive.raise_exception(error) if n < 0
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a rescue clause that stores a string" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          begin
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            label.text = name(n)
          end
          nil
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a method that raises after it stored a string" do
      let(:program_text) { <<~RUBY }
        def store_and_raise(label, n)
          label.text = name(n)
          Primitive.raise_exception(ReadError, "x")
        end
        def store(label, n)
          begin
            store_and_raise(label, n)
          rescue ReadError
            show("rescued")
          end
          nil
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("rescued\nread 9 failed\nm5\nm5\n") }
    end

    context "with an ensure clause that stores a string and returns" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          begin
            Primitive.raise_exception(ReadError, "x")
          ensure
            label.text = name(n)
            return nil
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a block that stores a string in a begin whose exception a method rescues" do
      let(:program_text) { <<~RUBY }
        def try(label)
          begin
            yield(label)
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            show("rescued")
          end
          nil
        end
        def store(label, n)
          try(label) { |given| given.text = name(n) }
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("rescued\nread 9 failed\nm5\nm5\n") }
    end

    context "with a rescue clause that stores a string and runs its begin again" do
      let(:program_text) { <<~RUBY }
        def try(label, n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError, "x") if n < 2
            fail(n) if n < 4
          rescue ReadError => e
            show(e.text)
            show(label.text || "none")
            label.text = name(n)
            retry
          end
          Primitive.raise_exception(LabelError.new(label))
        end
        def start = try(Label.new, 0)
        begin
          start
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("x\nnone\nread 2 failed\nm1\nread 3 failed\nm2\nm3\n") }
    end

    context "with a rescue clause that returns the string that an exception keeps" do
      let(:program_text) { <<~RUBY }
        def read(n)
          begin
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            return name(n)
          end
        end
        def read_and_fail(n)
          text = read(n)
          begin
            fail(9)
          rescue ReadError => e
            show(e.text)
            show(text)
          end
          text
        end
        def start = Primitive.raise_exception(ReadError.new(read_and_fail(5)))
        begin
          start
        rescue ReadError => e
          show(e.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a loop that stores more strings than the memory of exceptions has room for" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          show(label.text || "none")
          i = 0
          while i < 90
            i = i + 1
            label.text = name(n)
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("none\nread 9 failed\nm5\nm5\n") }
    end

    context "with a loop that calls a method that stores a string more often than the memory of exceptions allows" do
      let(:program_text) { <<~RUBY }
        def store_once(label, n) = label.text = name(n)
        def store(label, n)
          show(label.text || "none")
          i = 0
          while i < 90
            i = i + 1
            store_once(label, n)
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("none\nread 9 failed\nm5\nm5\n") }
    end
  end
end

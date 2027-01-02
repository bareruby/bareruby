# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:assembly) { File.read("main.s") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before do
      File.write("main.rb", "#{core_text}#{program_text}")
      files.each { |name, content| File.write(name, content) }
      Open3.capture2e("g++", "-Os", "-S", "main.cpp")
    end

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }
    let(:output) { program_output({ **files, "native.cpp" => native_text }) }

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
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class TypeError < StandardError
      end
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class Label
        attr_accessor :text
        def initialize(text) = @text = text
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
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that returns the strings that it makes" do
      let(:program_text) { <<~'RUBY' }
        def name(n) = "m#{n}"
        def names(n)
          show(name(n))
          names(n - 1) if 0 < n
          name(n)
        end
        show(names(1))
      RUBY

      it { is_expected.not_to include("exception_area") }
      it { expect(output).to eq("m1\nm0\nm1\n") }
    end

    context "with two loops that keep the objects that they create" do
      let(:program_text) { <<~'RUBY' }
        $first = Label.new("none")
        $last = Label.new("none")
        i = 0
        while i < 3
          i = i + 1
          $first = Label.new("m#{i}")
        end
        while i < 5
          i = i + 1
          $last = Label.new("m#{i}")
        end
        show($first.text)
        show($last.text)
      RUBY

      it { is_expected.not_to include("exception_area") }
      it { expect(output).to eq("m3\nm5\n") }
    end

    context "with a break that goes through a recursive method" do
      let(:program_text) { <<~'RUBY' }
        def countdown(n)
          yield(n)
          countdown(n - 1) { |x| yield(x) } if 0 < n
        end
        def label(n)
          countdown(n) { |x| break Label.new("m#{x}") if x < 2 }
        end
        show(label(3)&.text || "none")
        show(label(1)&.text || "none")
      RUBY

      it { is_expected.not_to include("exception_area") }
      it { expect(output).to eq("m1\nm1\n") }
    end

    context "with a raise of a variable that may be nil after a return" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        def read
          return nil
          Primitive.raise_exception($error)
        end
        read
        $label = Label.new("none")
        i = 0
        while i < 3
          i = i + 1
          $label.text = "m#{i}"
        end
        show($label.text)
      RUBY

      it { is_expected.not_to include("exception_area") }
      it { expect(output).to eq("m3\n") }
    end

    context "with an exception that never runs and whose initialize raises another one" do
      let(:program_text) { <<~RUBY }
        $error = ReadError.new("error")
        class TypeError
          def initialize = Primitive.raise_exception($error)
        end
        def read
          return nil
          Primitive.raise_exception($error)
        end
        read
        show("done")
      RUBY

      it { is_expected.not_to include("exception_area") }
      it { expect(output).to eq("done\n") }
    end

    context "with an exception that a rescue clause reads" do
      let(:program_text) { <<~'RUBY' }
        def read(n)
          Primitive.raise_exception(ReadError, "m#{n}") if n < 2
          "none"
        end
        begin
          show(read(2))
          show(read(1))
        rescue ReadError => e
          show(e.text)
        end
      RUBY

      it { is_expected.to include("exception_area") }
      it { expect(output).to eq("none\nm1\n") }
    end
  end
end

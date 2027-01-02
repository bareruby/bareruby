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
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class RuntimeError < StandardError
        attr_reader :message
        def initialize(message)
          @message = message
        end
      end
      class TypeError < StandardError
      end
      class Label
        attr_accessor :text
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
    CPP

    context "with a method that raises its parameter, which may be nil" do
      let(:program_text) { <<~RUBY }
        def raise_text(text) = Primitive.raise_exception(text)
        def try(label)
          raise_text(label.text)
        rescue RuntimeError => e
          show(e.message)
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label)
        label.text = "first"
        try(label)
      RUBY

      it { is_expected.to eq("type error\nfirst\n") }
    end

    context "with a raise of the value of a method that may return nil" do
      let(:program_text) { <<~RUBY }
        class Label
          def take
            show("take")
            @text
          end
        end
        def try(label)
          Primitive.raise_exception(label.take)
        rescue RuntimeError => e
          show(e.message)
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label)
        label.text = "first"
        try(label)
      RUBY

      it { is_expected.to eq("take\ntype error\ntake\nfirst\n") }
    end

    context "with a raise of a string that one branch makes or of the nil of the other branch" do
      let(:program_text) { <<~'RUBY' }
        def try(label, named)
          Primitive.raise_exception(named ? "#{label.text}!" : nil)
        rescue RuntimeError => e
          show(e.message)
        rescue TypeError
          show("type error")
        end
        label = Label.new
        label.text = "first"
        try(label, false)
        try(label, true)
      RUBY

      it { is_expected.to eq("type error\nfirst!\n") }
    end

    context "with a method that raises a class with its parameter, which may be nil" do
      let(:program_text) { <<~RUBY }
        def fail_with(text) = Primitive.raise_exception(RuntimeError, text)
        def try(label)
          fail_with(label.text)
        rescue RuntimeError => e
          show(e.message || "no message")
        end
        label = Label.new
        try(label)
        label.text = "first"
        try(label)
      RUBY

      it { is_expected.to eq("no message\nfirst\n") }
    end

    context "with a raise of a class with nil" do
      let(:program_text) { <<~RUBY }
        begin
          Primitive.raise_exception(RuntimeError, nil)
        rescue RuntimeError => e
          show(e.message || "no message")
        end
      RUBY

      it { is_expected.to eq("no message\n") }
    end

    context "with a raise of a class that may be nil with a message that may be nil" do
      let(:program_text) { <<~RUBY }
        def try(label, known)
          Primitive.raise_exception(known ? RuntimeError : nil, label.text)
        rescue RuntimeError => e
          show(e.message || "no message")
        rescue TypeError
          show("type error")
        end
        label = Label.new
        try(label, false)
        try(label, true)
        label.text = "first"
        try(label, false)
        try(label, true)
      RUBY

      it { is_expected.to eq("type error\nno message\ntype error\nfirst\n") }
    end
  end
end

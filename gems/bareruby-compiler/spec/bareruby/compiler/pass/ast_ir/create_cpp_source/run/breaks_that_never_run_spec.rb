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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
        def raise(...) = Primitive.raise_exception(...)
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Failure < StandardError
      end
      class Box
        attr_reader :value
        def initialize(value) = @value = value
      end
      class Tool
        def give(n, &b) = b.call(n)
      end
      def failing = raise(Failure)
      def pass(n, &b) = b.call(n)
      def twice(n, &b)
        b.call(n)
        b.call(n + 1)
      end
      # The ensure clause ends every jump out of the block.
      def seven(n, &b)
        b.call(n)
        3
      ensure
        return 7
      end
      def tool(n) = n < 5 ? Tool.new : nil
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP
    context "with break after next" do
      let(:program_text) { <<~RUBY }
        value = pass(4) { |x| show(x); next 3; break }
        show(value)
        show(pass(5) { |x| show(x); next 3; break nil })
      RUBY

      it { is_expected.to eq("4\n3\n5\n3\n") }
    end

    context "with break after return in the block of a method that never ends" do
      let(:program_text) { <<~RUBY }
        def number(n)
          value = twice(n) { |x| show(x); return 7; break 1 }
          show(value)
          9
        end
        def text(n) = twice(n) { |x| show(x); return "k"; break "s" }
        def box(n) = twice(n) { |x| show(x); return Box.new(x + 5); break Box.new(1) }
        show(number(1))
        show(text(2))
        show(box(3).value)
      RUBY

      it { is_expected.to eq("1\n7\n2\nk\n3\n8\n") }
    end

    context "with break after a call that always raises" do
      let(:program_text) { <<~RUBY }
        def value(n) = n < 2 ? pass(n) { |x| show(x); failing; break 1 } : twice(n) { |x| show(x); failing; break 1 }
        def caught(n)
          show(value(n))
        rescue Failure
          show("failed")
        end
        caught(1)
        caught(2)
      RUBY

      it { is_expected.to eq("1\nfailed\n2\nfailed\n") }
    end

    context "with break after next in one of the ways of the block" do
      let(:program_text) { <<~RUBY }
        def some(n)
          value = pass(n) do |x|
            if x < 3
              next 5
              break
            end
            6
          end
          show(value)
        end
        some(1)
        some(4)
      RUBY

      it { is_expected.to eq("5\n6\n") }
    end

    context "with another break that an ensure clause ends" do
      let(:program_text) { <<~RUBY }
        value = pass(1) do |x|
          begin
            break "k"
          ensure
            next 3
          end
          break
        end
        show(value)
        def kept(n)
          value = pass(n) { |x| seven(x) { |y| break "k" }; return 7; break 1 }
          show(value)
          9
        end
        show(kept(2))
      RUBY

      it { is_expected.to eq("3\n7\n") }
    end

    context "with a block in another block" do
      let(:program_text) { <<~RUBY }
        value = pass(1) { |x| show(pass(x) { |y| next 4; break }); next 3; break }
        show(value)
        show(pass(2) { |x| break pass(x) { |y| next 5; break } })
      RUBY

      it { is_expected.to eq("4\n3\n5\n") }
    end

    context "with super" do
      let(:program_text) { <<~RUBY }
        class Upper
          def pass(n, &b) = b.call(n)
        end
        class Lower < Upper
          def pass(n)
            value = super { |x| show(x); next 3; break }
            show(value)
            super(n) { |x| show(x); return 5; break 1 }
          end
        end
        show(Lower.new.pass(4))
      RUBY

      it { is_expected.to eq("4\n3\n4\n5\n") }
    end

    context "with a call that only a receiver other than nil accepts" do
      let(:program_text) { <<~RUBY }
        def called(n)
          value = tool(n).give(n) { |x| next 3; break }
          show(value)
        rescue NoMethodError
          show("no method")
        end
        show(pass(1) { |x| next tool(x)&.give(x) { |y| next 3; break }; break })
        called(1)
        called(6)
      RUBY

      it { is_expected.to eq("3\n3\nno method\n") }
    end

    context "with break that runs in a call that only a receiver other than nil accepts" do
      let(:program_text) { <<~RUBY }
        def called(n)
          value = tool(n).give(n) { |x| break if x == 1; 4 }
          show(value)
        end
        called(1)
        called(2)
      RUBY

      it { is_expected.to eq("nil\n4\n") }
    end
  end
end

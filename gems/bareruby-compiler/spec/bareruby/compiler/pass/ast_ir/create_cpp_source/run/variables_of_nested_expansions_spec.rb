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
      end
      class NilClass
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      # Calls of a method that names its block parameter are not expanded.
      def pass(value, &block)
        block.call(value)
        nil
      end
      def keep(value)
        found = nil
        show(found)
        pass(value) { |x| found = x }
        show(found)
        yield(value + 1)
        nil
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that calls itself from two places and has a local variable that a block assigns" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          found = nil
          visit(n + 2) { |x| found = x; show(found) } if n < 2
          yield(n)
          visit(n + 1) { |x| 3 } if n < 2
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("2\n0\n3\n") }
    end

    context "with a method that calls itself from two places and has a parameter that a block assigns" do
      let(:program_text) { <<~RUBY }
        def visit(n, found)
          visit(n + 2, nil) { |x| found = x } if n < 2
          yield(n)
          visit(n + 1, 7) { |x| 3 } if n < 2
          show(found)
          nil
        end
        visit(0, nil) { |x| show(x) }
      RUBY

      it { is_expected.to eq("nil\n0\nnil\n7\n3\n2\n") }
    end

    context "with a method that calls itself from two places, one of them in an ensure clause" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          found = nil
          begin
            visit(n + 2) { |x| found = x; show(found) } if n < 2
            yield(n)
          ensure
            show(found)
            visit(n + 1) { |x| 3 } if n < 2
          end
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("2\nnil\n0\n2\n3\nnil\n3\nnil\n") }
    end

    context "with loops that run a method that calls a method with a local variable that a block assigns" do
      let(:program_text) { <<~RUBY }
        def keep_twice(value)
          i = 0
          while i < 2
            keep(value + i) { |x| show(x) }
            i = i + 1
          end
          yield
          nil
        end
        i = 0
        while i < 2
          keep_twice(5) { show(i) }
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("nil\n5\n6\nnil\n6\n7\n0\nnil\n5\n6\nnil\n6\n7\n1\n") }
    end

    context "with methods that call each other and pass blocks that call a method with such a variable" do
      let(:program_text) { <<~RUBY }
        def first(n)
          yield(n)
          second(n + 1) { |x| keep(x) { |y| show(y + 10) } } if n < 2
          nil
        end
        def second(n)
          yield(n)
          first(n + 1) { |x| keep(x) { |y| show(y + 30) } } if n < 2
          nil
        end
        first(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\nnil\n1\n12\nnil\n2\n33\n") }
    end

    context "with a method that passes a block with a call to itself and that another method calls" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          yield(n)
          visit(n + 1) { |x| keep(x) { |y| show(y + 10) } } if n < 2
          nil
        end
        def start(n)
          visit(n) { |x| show(x + 100) }
          yield(n)
          nil
        end
        start(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("100\nnil\n1\n12\nnil\n2\n13\n0\n") }
    end
  end
end

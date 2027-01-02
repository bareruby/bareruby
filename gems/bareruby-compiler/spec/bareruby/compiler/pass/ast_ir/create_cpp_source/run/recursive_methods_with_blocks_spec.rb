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
        Primitive.native_def :>, function: :greater, returns: Bool, parameters: { self: Int, other: Int }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::greater(int32_t value, int32_t other) { return value > other; }
    CPP

    context "with a method that calls itself with blocks of several types" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          yield(n)
          visit(n + 1) { |x| show(x + 10); 1 } if n < 2
          visit(n + 1) { |x| nil } if n < 2
          visit(n + 1) { |x| x > 1 } if n < 2
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n11\n12\n12\n12\n") }
    end

    context "with methods that call each other with blocks of several types" do
      let(:program_text) { <<~RUBY }
        def first(n)
          yield(n)
          second(n + 1) { |x| show(x + 10); 1 } if n < 2
          second(n + 1) { |x| nil } if n < 2
          second(n + 1) { |x| show(x + 20); x > 1 } if n < 2
          nil
        end
        def second(n)
          yield(n)
          first(n + 1) { |x| show(x + 30); x > 1 } if n < 2
          first(n + 1) { |x| nil } if n < 2
          first(n + 1) { |x| show(x + 40); 1 } if n < 2
          nil
        end
        first(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n11\n32\n42\n32\n42\n21\n32\n42\n") }
    end

    context "with a method that calls itself in the blocks that it passes to itself" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          total = n
          yield(n)
          visit(n + 1) { |x| visit(x + 1) { |y| total = total + y; 1 } if x < 2; 2 } if n < 2
          visit(n + 1) { |x| visit(x + 1) { |y| y > 1 } if x < 2; nil } if n < 2
          visit(n + 1) { |x| total = total + x; x > 1 } if n < 2
          show(total)
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n2\n2\n2\n2\n3\n2\n2\n2\n2\n3\n2\n2\n2\n3\n3\n") }
    end

    context "with a method that calls itself with blocks of several types in an ensure clause too" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          begin
            yield(n)
            visit(n + 1) { |x| show(x); 1 } if n < 2
            visit(n + 1) { |x| nil } if n < 2
          ensure
            show(n + 100)
            visit(n + 1) { |x| x > 1 } if n < 2
          end
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n1\n2\n102\n102\n101\n102\n2\n102\n102\n101\n102\n100\n2\n102\n102\n101\n102\n") }
    end

    context "with a method that calls itself with blocks of several types that break and go to their next run" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          yield(n)
          show(visit(n + 1) { |x| break 7 if x > 1; 1 }) if n < 2
          visit(n + 1) { |x| break if x > 1; nil } if n < 2
          visit(n + 1) { |x| next false if x > 1; show(x); x > 1 } if n < 2
          nil
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n7\nnil\n7\n1\n7\n") }
    end
  end
end

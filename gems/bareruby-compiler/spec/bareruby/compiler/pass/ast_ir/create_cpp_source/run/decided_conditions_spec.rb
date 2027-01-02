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
        def ! = self ? false : true
      end
      module Kernel
        def nil? = false
      end
      class Object < BasicObject
        include Kernel
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class NilClass
        def nil? = true
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that adds to its parameter only where a call of nil? on it gives false" do
      let(:program_text) { <<~RUBY }
        def inc(a) = a.nil? ? 0 : a + 1
        show(inc(nil))
        show(inc(3))
      RUBY

      it { is_expected.to eq("0\n4\n") }
    end

    context "with an addition to a variable that is nil where a call of nil? on it gives false" do
      let(:program_text) { <<~RUBY }
        x = nil
        if x.nil?
          show(1)
        else
          show(x + 1)
        end
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with a method that returns before it subtracts from its parameter where ! on it gives true" do
      let(:program_text) { <<~RUBY }
        def dec(a)
          return 0 if !a
          a - 1
        end
        show(dec(nil))
        show(dec(3))
      RUBY

      it { is_expected.to eq("0\n2\n") }
    end

    context "with a method that adds its parameters only where an && of them is truthy" do
      let(:program_text) { <<~RUBY }
        def add(a, b) = a && b ? a + b : 0
        show(add(nil, 2))
        show(add(1, 2))
      RUBY

      it { is_expected.to eq("0\n3\n") }
    end

    context "with a while that adds its parameter only while a call of nil? on it gives false" do
      let(:program_text) { <<~RUBY }
        def total(step)
          sum = 0
          while !step.nil? && sum < 5
            sum = sum + step
          end
          sum
        end
        show(total(nil))
        show(total(2))
      RUBY

      it { is_expected.to eq("0\n6\n") }
    end

    context "with an until that adds its parameter only until a call of nil? on it gives true" do
      let(:program_text) { <<~RUBY }
        def total(step)
          sum = 0
          until step.nil? || 5 < sum
            sum = sum + step
          end
          sum
        end
        show(total(nil))
        show(total(2))
      RUBY

      it { is_expected.to eq("0\n6\n") }
    end

    context "with a method that compares its parameters only where an && of them is truthy" do
      let(:program_text) { <<~RUBY }
        def gap(x, y)
          if x && y && y < x then x - y else 0 end
        end
        show(gap(nil, 1))
        show(gap(5, 2))
      RUBY

      it { is_expected.to eq("0\n3\n") }
    end

    context "with a condition that is an && whose left side is an && that is always nil" do
      let(:program_text) { <<~RUBY }
        def pick(c, v) = c ? v : nil
        a = pick(true, 1)
        b = pick(true, 2)
        a = nil
        show(((a && b) && b.nil?) ? 1 : 2)
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a method whose value is an && whose left side is an && that is always nil" do
      let(:program_text) { <<~RUBY }
        def both(a, b) = (a && b) && b.nil?
        show(both(nil, 2) ? 1 : 2)
        show(both(1, 2) ? 1 : 2)
      RUBY

      it { is_expected.to eq("2\n2\n") }
    end

    context "with a method whose value is an || whose left side is an || that is never nil" do
      let(:program_text) { <<~RUBY }
        def first(x, y, z) = (x || y) || z
        show(first(1, nil, 3))
        show(first(nil, nil, 3))
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end
  end
end

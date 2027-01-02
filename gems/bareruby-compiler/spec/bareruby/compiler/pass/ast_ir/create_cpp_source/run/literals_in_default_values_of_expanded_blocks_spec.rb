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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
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
      class Exception
      end
      class StandardError < Exception
      end
      def once = yield
      def twice
        yield
        yield
      end
      def pass_on(&block) = block.call
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a lambda literal in the default value of a block parameter" do
      let(:program_text) { <<~RUBY }
        once { |a = -> { 4 }.call| show(a) }
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with blocks of lambda and proc in the default values of block parameters" do
      let(:program_text) { <<~RUBY }
        once { |a = lambda { 4 }.call, b = proc { |number = 5| number }.call| show(a + b) }
      RUBY

      it { is_expected.to eq("9\n") }
    end

    context "with a block of a method that calls it in the default value of a block parameter" do
      let(:program_text) { <<~RUBY }
        once { |a = pass_on { 4 }| show(a) }
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a call of the same method in the default value of a parameter of the block that it passes" do
      let(:program_text) { <<~RUBY }
        show(once { |a = once { |b = 4| b + 1 }| show(a); a + 1 })
      RUBY

      it { is_expected.to eq("5\n6\n") }
    end

    context "with literals in the default values of the parameters of a literal in a default value" do
      let(:program_text) { <<~RUBY }
        once { |a = ->(b = pass_on { |c = -> { 4 }.call| c + 1 }) { b + 10 }.call| show(a) }
      RUBY

      it { is_expected.to eq("15\n") }
    end

    context "with literals that read the parameters before them in default values of block parameters" do
      let(:program_text) { <<~RUBY }
        once { |a = -> { 1 }.call, b = pass_on { a + 1 }, c: -> { a + b }.call, d: once { c + 9 }| show(b); show(c); show(d) }
      RUBY

      it { is_expected.to eq("2\n3\n12\n") }
    end

    context "with a literal in the default value of a parameter of a block that runs twice" do
      let(:program_text) { <<~RUBY }
        def count(from)
          twice { |a = -> { from = from + 1; from }.call| show(a) }
          show(from + 10)
        end
        count(1)
        count(5)
      RUBY

      it { is_expected.to eq("2\n3\n13\n6\n7\n17\n") }
    end

    context "with a literal in the default value of a parameter that only one of two yields passes a value for" do
      let(:program_text) { <<~RUBY }
        def some
          yield
          yield 7
        end
        some { |a = -> { 4 }.call| show(a) }
      RUBY

      it { is_expected.to eq("4\n7\n") }
    end

    context "with a lambda in a default value that the block calls later" do
      let(:program_text) { <<~RUBY }
        twice { |a = -> { 4 }| show(a.call); show(a.call + 1) }
      RUBY

      it { is_expected.to eq("4\n5\n4\n5\n") }
    end

    context "with a literal in the default value of a parameter of a block in a method that calls itself" do
      let(:program_text) { <<~RUBY }
        def fall(number, &block)
          twice { |a = -> { number }.call| show(a + 10); block.call }
          fall(number + 1) { |a = -> { number }.call| show(a) } if number < 2
        end
        fall(0) { |a = -> { 9 }.call| show(a) }
      RUBY

      it { is_expected.to eq("10\n9\n10\n9\n11\n0\n11\n0\n12\n1\n12\n1\n") }
    end

    context "with literals in the default values of blocks in methods that call each other" do
      let(:program_text) { <<~RUBY }
        def rise(number)
          once { |a = pass_on { number }| show(a) }
          sink(number + 1) if number < 3
        end
        def sink(number)
          once { |a = -> { number + 20 }.call| show(a) }
          rise(number + 1)
        end
        rise(0)
      RUBY

      it { is_expected.to eq("0\n21\n2\n23\n4\n") }
    end

    context "with a literal in the default value of a parameter of a block that super passes" do
      let(:program_text) { <<~RUBY }
        class Base
          def go = yield
        end
        class Leaf < Base
          def go
            super { |a = pass_on { 6 }| show(a) }
            once { |a = -> { 7 }.call| show(a) }
          end
        end
        Leaf.new.go
      RUBY

      it { is_expected.to eq("6\n7\n") }
    end

    context "with a literal in the default value of a parameter of a block in an ensure clause that several ways run" do
      let(:program_text) { <<~RUBY }
        def leave(number)
          begin
            return 1 if number < 2
            show(20)
          ensure
            once { |a = -> { number + 5 }.call| show(a) }
          end
          2
        end
        show(leave(1))
        show(leave(2))
      RUBY

      it { is_expected.to eq("6\n1\n20\n7\n2\n") }
    end

    context "with literals that end with next, break and return in the default values of block parameters" do
      let(:program_text) { <<~RUBY }
        def leave(number)
          once { |a = pass_on { next 5 if number < 2; 6 }| show(a) }
          once { |a = pass_on { break 15 if number < 2; 16 }| show(a) }
          once { |a = -> { return 25 if number < 2; 26 }.call| show(a) }
          once { |a = pass_on { return 35 if number < 2; 36 }| show(a) }
          40
        end
        show(leave(1))
        show(leave(2))
      RUBY

      it { is_expected.to eq("5\n15\n25\n35\n6\n16\n26\n36\n40\n") }
    end

    context "with a block that breaks through an ensure clause in the default value of a parameter of a block" do
      let(:program_text) { <<~RUBY }
        def closing
          yield
        ensure
          show(30)
        end
        twice { |a = closing { break 5 }| show(a) }
      RUBY

      it { is_expected.to eq("30\n5\n30\n5\n") }
    end
  end
end

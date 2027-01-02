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
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      # A block given to outer that calls outer forms a cycle of calls, because one copy of outer serves both calls.
      def inner(n, &b) = b.call(n)
      def outer(n, &b) = inner(n) { |x| b.call(x) }
      def twice(n, &b)
        b.call(n)
        b.call(n + 1)
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with return in a block inside a block of the same method" do
      let(:program_text) { <<~RUBY }
        def find(a)
          outer(a) do |x|
            outer(x) { |y| return y if y < 3 }
            show(7)
          end
          8
        end
        show(find(1))
        show(find(4))
      RUBY

      it { is_expected.to eq("1\n7\n8\n") }
    end

    context "with return of a variable that is set to nil after the call that returns it" do
      let(:program_text) { <<~RUBY }
        def find(a)
          found = 5
          twice(a) do |x|
            outer(x) { |y| outer(y) { |z| return found if 1 < z } }
            found = nil
          end
          6
        end
        show(find(1))
        show(find(2))
      RUBY

      it { is_expected.to eq("nil\n5\n") }
    end

    context "with break at two levels of blocks of the same method" do
      let(:program_text) { <<~RUBY }
        def find(a)
          outer(a) do |x|
            outer(x) do |y|
              outer(y) { |z| break z if 1 < z }
              break 7 if 2 < y
              8
            end
          end
        end
        show(find(2))
        show(find(3))
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with break in one block and an assignment of the value of a call in another" do
      let(:program_text) { <<~RUBY }
        def wrapped(n, &b) = outer(n) { |x| b.call(x) }
        def find(a)
          found = 1
          wrapped(a) { |x| break if 3 < x }
          wrapped(a) { |x| found = outer(x) { |y| y + 1 } }
          found
        end
        show(find(1))
        show(find(4))
      RUBY

      it { is_expected.to eq("2\n5\n") }
    end
  end
end

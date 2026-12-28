# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(converted_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      module Kernel
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        def raise(...) = Primitive.raise_exception(...)
      end
      class Object < BasicObject
        include Kernel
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
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      # Calls of a method that names its block are not expanded.
      def twice(n, &b)
        yield n
        yield n + 1
        0
      end
      def give(n, &b)
        r = b.call(n)
        show(99)
        r
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Kernel::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with return, break and next that end the call of a lambda" do
      let(:program_text) { <<~RUBY }
        f = lambda do |x|
          next 5 if x < 1
          return 6 if x < 2
          break 7 if x < 3
          8
        end
        show(f.call(0))
        show(f.call(1))
        show(f.call(2))
        show(f.call(3))
      RUBY

      it { is_expected.to eq("5\n6\n7\n8\n") }
    end

    context "with next that ends the call of a block" do
      let(:program_text) { <<~RUBY }
        show(give(0) { |x| next 5 if x < 1; 6 })
        show(give(1) { |x| next 5 if x < 1; 6 })
      RUBY

      it { is_expected.to eq("99\n5\n99\n6\n") }
    end

    context "with return in a block that a method yields to" do
      let(:program_text) { <<~RUBY }
        def find(k)
          twice(1) { |x| return x + 10 if x == k; show(x) }
          0
        end
        show(find(1))
        show(find(2))
        show(find(3))
      RUBY

      it { is_expected.to eq("11\n1\n12\n1\n2\n0\n") }
    end

    context "with return without a value in a block" do
      let(:program_text) { <<~RUBY }
        def visit(k)
          twice(1) { |x| return if x == k; show(x) }
          show(9)
        end
        visit(2)
        visit(3)
      RUBY

      it { is_expected.to eq("1\n1\n2\n9\n") }
    end

    context "with return in a block inside a lambda" do
      let(:program_text) { <<~RUBY }
        def run
          f = lambda do |k|
            twice(1) { |x| return x + 10 if x == k }
            0
          end
          show(f.call(2))
          show(f.call(5))
          7
        end
        show(run)
      RUBY

      it { is_expected.to eq("12\n0\n7\n") }
    end

    context "with break that gives its value to the call that takes the block" do
      let(:program_text) { <<~RUBY }
        def pick(k)
          r = twice(1) { |x| break x + 20 if x == k; show(x) }
          show(r)
          r + 100
        end
        show(pick(2))
        show(pick(3))
      RUBY

      it { is_expected.to eq("1\n22\n122\n1\n2\n0\n100\n") }
    end

    context "with break without a value" do
      let(:program_text) { <<~RUBY }
        r = twice(1) { |x| break if x == 2; show(x) }
        show(r ? r : 8)
      RUBY

      it { is_expected.to eq("1\n8\n") }
    end

    context "with break in a block of new" do
      let(:program_text) { <<~RUBY }
        class Box
          attr_reader :v
          def initialize(v, &b)
            @v = v
            yield v
            yield v + 1
          end
        end
        def make(k)
          b = Box.new(1) { |x| break if x == k; show(x) }
          b ? b.v : 0
        end
        show(make(2))
        show(make(5))
      RUBY

      it { is_expected.to eq("1\n0\n1\n2\n1\n") }
    end

    context "with break in a loop that runs the call again" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          i = i + 1
          show(give(i) { |x| next 0 if x < 2; break x + 100; 1 })
        end
      RUBY

      it { is_expected.to eq("99\n0\n102\n103\n") }
    end
  end
end

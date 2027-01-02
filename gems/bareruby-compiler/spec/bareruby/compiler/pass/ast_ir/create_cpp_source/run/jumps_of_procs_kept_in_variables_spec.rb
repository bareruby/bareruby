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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Box
        attr_accessor :item
        def initialize(item) = @item = item
      end
      # Every block of the program goes through this one method.
      def countdown(n)
        yield(n)
        countdown(n - 1) { |x| yield(x) } if 0 < n
      end
      def pass(n, &b) = countdown(n, &b)
      def same(value) = value
      # The blocks have one type because each of them returns an Integer.
      def shown(value)
        show(value)
        value
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with a variable for each of two Procs" do
      let(:program_text) { <<~RUBY }
        def run(n)
          one = proc { |x| return 5 if x == 3; 3 }
          two = proc { |x| return "k" if x == 1; shown(x) }
          countdown(n, &one)
          begin
            countdown(n, &two)
          ensure
            return 7
          end
        end
        show(run(0))
        show(run(2))
        show(run(3))
      RUBY

      it { is_expected.to eq("0\n7\n2\n7\n5\n") }
    end

    context "with a variable that takes several Procs" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          begin
            kept = proc { |x| return "a" if x == 0; shown(x) }
            kept = proc { |x| return "b" if x == 1; shown(x + 10) } if n == 2
            countdown(n, &kept)
            kept = proc { |x| return "c" if x == 1; shown(x + 20) }
            countdown(n, &kept)
            show(30)
          ensure
            return 7
          end
        end
        show(run(1))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("1\n7\n12\n7\n5\n") }
    end

    context "with a Proc that a later round of a loop passes" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          round = 0
          kept = proc { |x| shown(x) }
          while round < 3
            round += 1
            begin
              countdown(n, &kept)
            ensure
              return round + 40 if round == 3
            end
            kept = proc { |x| return 6 if x == 1; shown(x + 10) }
          end
          8
        end
        show(run(0))
        show(run(1))
        show(run(4))
      RUBY

      it { is_expected.to eq("0\n10\n10\n43\n1\n0\n6\n5\n") }
    end

    context "with a Proc that another block assigns" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          kept = proc { |x| shown(x) }
          change = proc { |x| kept = proc { |y| return "k" if y == x; shown(y + 10) } }
          change.call(1)
          begin
            countdown(n, &kept)
          ensure
            return 7
          end
        end
        show(run(0))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("10\n7\n12\n7\n5\n") }
    end

    context "with a variable that takes the value of another variable or nil" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          begin
            first = nil
            first = proc { |x| return "a" if x == 0; shown(x) } if n == 1
            first ||= proc { |x| return "b" if x == 1; shown(x + 10) }
            second = first
            first = second
            countdown(n, &first)
          ensure
            return 7
          end
        end
        show(run(1))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("1\n7\n12\n7\n5\n") }
    end

    context "with a block parameter that the method assigns" do
      let(:program_text) { <<~RUBY }
        def replace(n, &block)
          block = proc { |x| shown(x + 20) } if n == 2
          countdown(n, &block)
        end
        def run(n)
          replace(n) { |x| return 5 if x == 4; 3 }
          begin
            replace(n) { |x| return "k" if x == 1; shown(x) }
          ensure
            return 7
          end
        end
        show(run(1))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("7\n22\n21\n20\n22\n21\n20\n7\n5\n") }
    end

    context "with a lambda and a Proc that proc takes with &" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          begin
            kept = ->(x) { return 6 if x == 1; show(x) }
            countdown(n, &kept)
            source = proc { |x| return "k" if x == 1; shown(x + 10) }
            kept = proc(&source)
            countdown(n, &kept)
          ensure
            return 7
          end
        end
        show(run(0))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("0\n10\n7\n2\n0\n12\n7\n5\n") }
    end

    context "with a Proc written after &" do
      let(:program_text) { <<~RUBY }
        def run(n)
          countdown(n, &proc { |x| return 5 if x == 4; 3 })
          begin
            countdown(n, &proc { |x| return "k" if x == 1; shown(x) })
          ensure
            return 7
          end
        end
        show(run(0))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("0\n7\n2\n7\n5\n") }
    end

    context "with a Proc that passes another variable on" do
      let(:program_text) { <<~RUBY }
        def run(n)
          other = proc { |x| return 5 if x == 4; 3 }
          countdown(n, &other)
          inner = proc { |x| shown(x) }
          kept = proc { |x| pass(x, &inner) }
          begin
            inner = proc { |x| return "k" if x == 1; shown(x + 10) }
            pass(n, &kept)
          ensure
            return 7
          end
        end
        show(run(0))
        show(run(2))
        show(run(4))
      RUBY

      it { is_expected.to eq("10\n7\n12\n7\n5\n") }
    end

    context "with values that the assignments of a variable do not tell" do
      let(:program_text) { <<~RUBY }
        def from_method(n)
          kept = proc { |x| shown(x) }
          kept = same(proc { |x| return 5 if x == 1; 3 }) if n == 2
          countdown(n, &kept)
          8
        end
        def from_attribute(n)
          box = Box.new(proc { |x| shown(x) })
          box.item = proc { |x| return 6 if x == 1; 3 } if n == 2
          kept = box.item
          countdown(n, &kept)
          8
        end
        def from_global_variable(n)
          $kept = proc { |x| return 7 if x == n; 3 }
          kept = $kept
          pass(2, &kept)
          8
        end
        show(from_method(1))
        show(from_method(2))
        show(from_attribute(1))
        show(from_attribute(2))
        show(from_global_variable(1))
        show(from_global_variable(3))
      RUBY

      it { is_expected.to eq("1\n0\n8\n5\n1\n0\n8\n6\n7\n8\n") }
    end

    context "with parameters that take a Proc" do
      let(:program_text) { <<~RUBY }
        def give(n, kept)
          kept = proc { |x| shown(x + 10) } if n == 0
          countdown(n, &kept)
          4
        end
        def give_default(n, kept = proc { |x| shown(x + 20) }) = countdown(n, &kept)
        def run(n)
          show(give(n, proc { |x| return 5 if x == 2; 3 }))
          give_default(0)
          give_default(n, proc { |x| return 6 if x == 1; 3 })
          accept = proc { |y, kept| countdown(y, &kept) }
          accept.call(n, proc { |x| return 7 if x == 0; 3 })
          8
        end
        show(run(0))
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("10\n4\n20\n7\n4\n20\n6\n5\n") }
    end

    context "with a Proc that is called after its method ends" do
      let(:program_text) { <<~RUBY }
        def run(n)
          $kept = proc { |x| return 5 if x == 1; x + 10 }
          other = proc { |x| shown(x) }
          countdown(n, &other)
          8
        end
        show(run(0))
        show($kept.call(0))
        begin
          $kept.call(1)
        rescue LocalJumpError
          show(9)
        end
      RUBY

      it { is_expected.to eq("0\n8\n10\n9\n") }
    end
  end
end

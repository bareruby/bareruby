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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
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
      end
      class Exception
      end
      class Boom < Exception
      end
      class Bang < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def bang = Primitive.raise_exception(Bang)
      def give = yield
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a block that raises and a block that returns a value" do
      let(:program_text) { <<~RUBY }
        def failing(k)
          give { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          give { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method that calls its block parameter" do
      let(:program_text) { <<~RUBY }
        def run(&block) = block.call
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method that passes on its block parameter" do
      let(:program_text) { <<~RUBY }
        def run(&block) = give(&block)
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with methods that yield from the blocks they pass on" do
      let(:program_text) { <<~RUBY }
        def inner = give { yield }
        def outer = inner { yield }
        def failing(k)
          outer { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          outer { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a super that passes on the block" do
      let(:program_text) { <<~RUBY }
        class Base
          def run = yield
        end
        class Child < Base
          def run = super
        end
        def failing(k)
          Child.new.run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          Child.new.run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a super with a block that yields" do
      let(:program_text) { <<~RUBY }
        class Base
          def run = yield
        end
        class Child < Base
          def run = super() { yield }
        end
        def failing(k)
          Child.new.run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          Child.new.run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method that calls itself with a block that yields" do
      let(:program_text) { <<~RUBY }
        def run(n) = n < 1 ? yield : run(n - 1) { yield }
        def failing(k)
          run(2) { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run(2) { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method that calls itself with its block parameter" do
      let(:program_text) { <<~RUBY }
        def run(n, &block)
          return block.call if n < 1
          run(n - 1, &block)
        end
        def failing(k)
          run(2) { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run(2) { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method of Proc that calls self" do
      let(:program_text) { <<~RUBY }
        class Proc
          def run = call
        end
        def pass(&block) = block.run
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method of Proc that takes the block" do
      let(:program_text) { <<~RUBY }
        class Proc
          def pass(&block) = block.call
        end
        def run = proc { 5 }.pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method of Proc that passes on self" do
      let(:program_text) { <<~RUBY }
        class Proc
          def run = give(&self)
        end
        def pass(&block) = block.run
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method of Proc that passes on self with super" do
      let(:program_text) { <<~RUBY }
        module Runner
          def run = call
        end
        class Proc
          include Runner
          def run = super
        end
        def pass(&block) = block.run
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with a method of Proc that string interpolation calls" do
      let(:program_text) { <<~'RUBY' }
        class String
        end
        class Proc
          def to_s
            show(call)
            "a"
          end
        end
        def pass(&block)
          "#{block}"
          0
        end
        def run = pass { yield }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n0\n4\n0\n") }
    end

    context "with a default value that yields" do
      let(:program_text) { <<~RUBY }
        def pass(&block) = give(&block)
        def run = pass { |a = yield| a }
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with Procs passed with &" do
      let(:program_text) { <<~RUBY }
        def failing(k)
          block = proc { k < 2 ? boom : 6 }
          give(&block)
        rescue Boom
          7
        end
        def fixed
          block = proc { 4 }
          give(&block)
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n6\n4\n") }
    end

    context "with an ensure clause around the yield" do
      let(:program_text) { <<~RUBY }
        def run
          yield
        ensure
          show(0)
        end
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          1.5
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("0\n7\n0\n6\n0\n4\n") }
    end

    context "with blocks that raise different exceptions" do
      let(:program_text) { <<~RUBY }
        def first(k)
          give { k < 2 ? boom : 6 }
        rescue Bang
          1.5
        rescue Boom
          7
        end
        def second(k)
          give { k < 2 ? bang : 4 }
        rescue Boom
          1.5
        rescue Bang
          8
        end
        show(first(1))
        show(first(2))
        show(second(1))
        show(second(2))
      RUBY

      it { is_expected.to eq("7\n6\n8\n4\n") }
    end

    context "with blocks that raise the same exception" do
      let(:program_text) { <<~RUBY }
        def first(k)
          give { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def second(k)
          give { k < 3 ? boom : 5 }
        rescue Boom
          8
        end
        show(first(1))
        show(first(2))
        show(second(1))
        show(second(2))
        show(second(3))
      RUBY

      it { is_expected.to eq("7\n6\n8\n8\n5\n") }
    end

    context "with a rescue clause that raises the exception of the block again" do
      let(:program_text) { <<~RUBY }
        def run
          yield
        rescue Boom => e
          show(0)
          Primitive.raise_exception(e)
        end
        def failing(k)
          run { k < 2 ? boom : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          9
        end
        show(failing(1))
        show(failing(2))
        show(fixed)
      RUBY

      it { is_expected.to eq("0\n7\n6\n4\n") }
    end

    context "with a raise without an argument in a block that a rescue clause yields to" do
      let(:program_text) { <<~RUBY }
        def raise(...) = Primitive.raise_exception(...)
        def run
          boom
        rescue Boom
          yield
        end
        def failing(k)
          run { k < 2 ? raise : 6 }
        rescue Boom
          7
        end
        def fixed
          run { 9 }
        rescue Boom
          8
        end
        show(failing(2))
        show(failing(1))
        show(fixed)
      RUBY

      it { is_expected.to eq("6\n7\n9\n") }
    end

    context "with an ensure clause that raises after a return and a block that raises" do
      let(:program_text) { <<~RUBY }
        def run(k)
          yield
        ensure
          bang if 5 < k
        end
        def leave(k)
          run(k) { return 5 }
          8
        end
        def first(k)
          leave(k)
        rescue Bang
          9
        end
        def second(k)
          run(k) { boom }
        rescue Boom
          1
        rescue Bang
          9
        end
        show(first(1))
        show(first(6))
        show(second(1))
      RUBY

      it { is_expected.to eq("5\n9\n1\n") }
    end

    context "with a Proc in a global variable that yields to the block of an earlier call" do
      let(:program_text) { <<~RUBY }
        def run
          $kept = proc { yield } unless $kept
          $kept.call
        end
        def failing
          run { boom }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        show(failing)
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end

    context "with a Proc in an instance variable that yields to the block of an earlier call" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def run
            @kept = proc { yield } unless @kept
            @kept.call
          end
        end
        $keeper = Keeper.new
        def run = $keeper.run { yield }
        def failing
          run { boom }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        show(failing)
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end

    context "with a Proc that calls a Proc that yields to the block of an earlier call" do
      let(:program_text) { <<~RUBY }
        def run
          inner = proc { yield }
          $kept = proc { inner.call } unless $kept
          $kept.call
        end
        def failing
          run { boom }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        show(failing)
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end

    context "with a block parameter that takes the block of an earlier call" do
      let(:program_text) { <<~RUBY }
        def pass(&block)
          $kept = block unless $kept
          block = $kept
          block.call
        end
        def run = pass { yield }
        def failing
          run { boom }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        show(failing)
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end

    context "with a block parameter that takes the block of an earlier call in a loop" do
      let(:program_text) { <<~RUBY }
        def pass(&block)
          n = 0
          value = 0
          while n < 2
            value = block.call
            $kept = block unless $kept
            block = $kept
            n = n + 1
          end
          value
        end
        def run = pass { yield }
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        def failing
          run { boom }
        rescue Boom
          7
        end
        show(fixed)
        show(failing)
      RUBY

      it { is_expected.to eq("4\n7\n") }
    end

    context "with a method of Proc that takes the block of an earlier call as self" do
      let(:program_text) { <<~RUBY }
        class Proc
          def pass(&block) = call + block.call
        end
        def pass(&block)
          $kept = block unless $kept
          $kept.pass(&block)
        end
        def run = pass { yield }
        def failing
          run { boom }
        rescue Boom
          7
        end
        def fixed
          run { 4 }
        rescue Boom
          8
        end
        show(failing)
        show(fixed)
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end

    context "with a variable that the block assigns before it raises" do
      let(:program_text) { <<~RUBY }
        def run(k)
          value = nil
          give do
            value = 5
            k < 2 ? boom : 6
          end
          3
        rescue Boom
          value
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n3\n") }
    end
  end
end

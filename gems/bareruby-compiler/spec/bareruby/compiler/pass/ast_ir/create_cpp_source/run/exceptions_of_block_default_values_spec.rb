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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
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
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Boom < StandardError
      end
      class Bang < StandardError
      end
      class NoMethodError < StandardError
      end
      class CodeError < StandardError
        def initialize(code)
          @code = code
        end
        def code = @code
      end
      def boom = Primitive.raise_exception(Boom)
      def bang = Primitive.raise_exception(Bang)
      def closed
        yield
      ensure
        show(3)
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a proc that a method calls inside a begin with a rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (boom if k < 2)| show(7) }
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a block given to lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = lambda { |a = (k < 2 ? boom : 7)| show(a) }
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a lambda literal" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = ->(a = (k < 2 ? boom : 7)) { show(a) }
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a default value that always raises in one of two Procs that a variable refers to" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = k < 2 ? proc { |a = boom| show(6) } : proc { |a = 7| show(a) }
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a keyword parameter that one of two calls passes" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a, b: (k < 2 ? boom : 7)| show(a + b) }
          begin
            pr.call(1, b: 4)
            pr.call(1)
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n8\n5\n8\n") }
    end

    context "with a call that passes the parameter inside a begin whose rescue clause has a value of another type" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (k < 2 ? boom : 7)| a }
          value = begin
            pr.call(1)
          rescue Boom
            1.5
          end
          show(value)
          show(pr.call)
        end
        run(3)
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with a rescue clause around only the calls that pass the parameter" do
      let(:program_text) { <<~RUBY }
        def passing(pr)
          pr.call(1)
        rescue Boom
          show(4)
        end
        def run(k)
          pr = proc { |a = (k < 2 ? boom : 7)| show(a) }
          passing(pr)
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("1\n8\n1\n7\n") }
    end

    context "with a call that leaves out only the second of two parameters with default values" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (k < 3 ? boom : 1), b = (k < 2 ? bang : 2)| a + b }
          value = begin
            pr.call(1)
          rescue Boom
            1.5
          rescue Bang
            9
          end
          show(value)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("9\n3\n") }
    end

    context "with a yield that passes the parameter and one that leaves it out" do
      let(:program_text) { <<~RUBY }
        def twice
          value = begin
            yield(5)
          rescue Boom
            1.5
          end
          show(value)
          value = begin
            yield
          rescue Boom
            8
          end
          show(value)
        end
        def run(k) = twice { |a = (k < 2 ? boom : 7)| a }
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n8\n5\n7\n") }
    end

    context "with an array of one element that the call splats into two parameters" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a, b = (k < 2 ? boom : 4)| a + b }
          value = begin
            pr.call([1])
          rescue Boom
            8
          end
          show(value)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n5\n") }
    end

    context "with two blocks of one method and only the default value of the first one raising" do
      let(:program_text) { <<~RUBY }
        def run(k)
          value = begin
            closed { |a = (k < 2 ? boom : 6)| a }
          rescue Boom
            8
          end
          show(value)
          value = begin
            closed { |a = 4| a }
          rescue Boom
            1.5
          end
          show(value)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n8\n3\n4\n3\n6\n3\n4\n") }
    end

    context "with two default values that raise exceptions of different classes" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (k < 2 ? boom : 1), b = (show(a); k < 3 ? bang : 2)| show(a + b) }
          begin
            pr.call
          rescue Boom
            show(8)
          rescue Bang
            show(9)
          end
        end
        run(1)
        run(2)
        run(3)
      RUBY

      it { is_expected.to eq("8\n1\n9\n1\n3\n") }
    end

    context "with a default value that uses the parameter before it" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a, b = (a < 2 ? boom : a + 1)| show(b) }
          begin
            pr.call(k)
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n3\n") }
    end

    context "with a rescue clause around the literal and one around the call" do
      let(:program_text) { <<~RUBY }
        def make(k)
          proc { |a = (k < 2 ? boom : 7)| show(a) }
        rescue Boom
          show(4)
          proc { show(5) }
        end
        def run(k)
          make(k).call
        rescue Boom
          show(8)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with rescue and ensure clauses in the body of the block" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc do |a = (k < 2 ? boom : 7)|
            bang if k < 3
            show(a)
          rescue Boom, Bang
            show(5)
          ensure
            show(6)
          end
          begin
            pr.call
          rescue Boom
            show(8)
          end
        end
        run(1)
        run(2)
        run(3)
      RUBY

      it { is_expected.to eq("8\n5\n6\n7\n6\n") }
    end

    context "with a rescue clause in the default value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (begin; k < 2 ? boom : 7; rescue Boom; 5; end)| show(a) }
          pr.call
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n7\n") }
    end

    context "with a literal made while a rescue clause handles another exception" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = begin
            boom
          rescue Boom
            proc { |a = (k < 2 ? bang : 7)| show(a) }
          end
          begin
            pr.call
          rescue Bang
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a rescue clause that reads the exception" do
      let(:program_text) { <<~RUBY }
        def run(k)
          pr = proc { |a = (k < 2 ? Primitive.raise_exception(CodeError.new(k + 7)) : 7)| show(a) }
          begin
            pr.call
          rescue CodeError => e
            show(e.code)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a default value that calls a method on nil" do
      let(:program_text) { <<~RUBY }
        def run(k)
          n = k < 2 ? nil : k
          pr = proc { |a = (n + 5)| show(a) }
          begin
            pr.call
          rescue NoMethodError
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with a rescue clause in the method that yields to the block" do
      let(:program_text) { <<~RUBY }
        def rescued
          yield
        rescue Boom
          show(8)
        end
        def run(k)
          rescued { |a = (k < 2 ? boom : 7)| show(a) }
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n7\n") }
    end

    context "with an ensure clause in the method that yields to the block" do
      let(:program_text) { <<~RUBY }
        def run(k)
          closed { |a = (k < 2 ? boom : 7)| show(a) }
        rescue Boom
          show(8)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n8\n7\n3\n") }
    end

    context "with a method that passes the block on to another one" do
      let(:program_text) { <<~RUBY }
        def passed(&b) = closed(&b)
        def run(k)
          passed { |a = (k < 2 ? boom : 7)| show(a) }
        rescue Boom
          show(8)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n8\n7\n3\n") }
    end

    context "with super that passes the block on" do
      let(:program_text) { <<~RUBY }
        class Base
          def go
            yield
          ensure
            show(4)
          end
        end
        class Derived < Base
          def go = super
        end
        def run(k)
          Derived.new.go { |a = (k < 2 ? boom : 7)| show(a) }
        rescue Boom
          show(8)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("4\n8\n7\n4\n") }
    end

    context "with a block in the default value of another block" do
      let(:program_text) { <<~RUBY }
        def run(k)
          closed { |a = closed { |b = (k < 2 ? boom : 7)| b }| show(a) }
        rescue Boom
          show(8)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n3\n8\n3\n7\n3\n") }
    end

    context "with return in the default value of a block that a method with an ensure clause yields to" do
      let(:program_text) { <<~RUBY }
        def run(k)
          closed { |a = (return 5 if k < 2)| show(7) }
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("3\n5\n7\n3\n6\n") }
    end

    context "with return in the default value of a block that one method calls with an argument and another without" do
      let(:program_text) { <<~RUBY }
        def passed(&b) = b.call(4)
        def left_out(&b) = b.call
        def run(k)
          pr = proc { |a = (k < 2 ? (return 5) : 7)| a }
          show(passed(&pr))
          value = begin
            left_out(&pr)
          ensure
            show(9)
          end
          show(value)
          6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("4\n9\n5\n4\n9\n7\n6\n") }
    end

    context "with return in the default value of a proc that is called after its method has ended" do
      let(:program_text) { <<~RUBY }
        class LocalJumpError < StandardError
        end
        def make(k, now)
          $pr = proc { |a = (return if k < 2)| show(6) }
          $pr.call if now < 1
          nil
        end
        make(1, 0)
        make(3, 0)
        make(1, 1)
        begin
          $pr.call
        rescue LocalJumpError
          show(9)
        end
      RUBY

      it { is_expected.to eq("6\n9\n") }
    end

    context "with return in the default value of a lambda literal that its method returns" do
      let(:program_text) { <<~RUBY }
        def make(k) = ->(a = (return 5 if k < 2)) { 6 }
        show(make(1).call)
        show(make(2).call)
      RUBY

      it { is_expected.to eq("5\n6\n") }
    end
  end
end

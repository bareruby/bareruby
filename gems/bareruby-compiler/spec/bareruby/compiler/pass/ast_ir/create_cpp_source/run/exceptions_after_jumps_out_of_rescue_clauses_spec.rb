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
      class RuntimeError < Exception
      end
      class FirstError < Exception
      end
      class SecondError < Exception
      end
      def fail_first = Primitive.raise_exception(FirstError)
      def fail_second = Primitive.raise_exception(SecondError)
      def fail_again = Primitive.raise_exception
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) {
        std::printf("%d\\n", value);
        std::fflush(stdout);
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a return in a rescue clause and an outer ensure clause that rescues its own exception" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_first
            rescue FirstError
              return n if n < 4
            end
            show(1)
          ensure
            begin
              fail_second
            rescue SecondError
              show(2)
            end
          end
          9
        end
        show(run(3))
        show(run(5))
      RUBY

      it { is_expected.to eq("2\n3\n1\n2\n9\n") }
    end

    context "with a return in a rescue clause and an exception that the caller of the method rescues" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_first
            rescue FirstError
              return n
            end
          ensure
            begin
              fail_second
            ensure
              show(1)
            end
          end
        end
        begin
          run(3)
        rescue SecondError
          show(2)
        end
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a break and a next of a loop in rescue clauses" do
      let(:program_text) { <<~RUBY }
        count = 0
        while count < 5
          count = count + 1
          begin
            begin
              fail_first
            rescue FirstError
              next if count < 2
              show(count)
              break
            end
          ensure
            begin
              fail_second
            rescue SecondError
              show(7)
            end
          end
        end
        show(count)
      RUBY

      it { is_expected.to eq("7\n2\n7\n2\n") }
    end

    context "with a break and a next of a block in rescue clauses" do
      let(:program_text) { <<~RUBY }
        def twice
          show(yield(1))
          yield(2)
        end
        value = twice do |n|
          begin
            begin
              fail_first
            rescue FirstError
              next 5 if n < 2
              break 6
            end
          ensure
            begin
              fail_second
            rescue SecondError
              show(7)
            end
          end
        end
        show(value)
      RUBY

      it { is_expected.to eq("7\n5\n7\n6\n") }
    end

    context "with a lambda that returns from a rescue clause" do
      let(:program_text) { <<~RUBY }
        code = ->(n) do
          begin
            begin
              fail_first
            rescue FirstError
              return n
            end
          ensure
            begin
              fail_second
            rescue SecondError
              show(1)
            end
          end
        end
        show(code.call(3))
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a return of a block that a rescue clause of the method runs" do
      let(:program_text) { <<~RUBY }
        def guarded
          begin
            begin
              fail_first
            rescue FirstError
              yield
            end
          ensure
            begin
              fail_second
            ensure
              show(1)
            end
          end
        end
        def run
          guarded { return 5 }
          6
        end
        begin
          run
        rescue SecondError
          show(2)
        end
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a return of a stored Proc that a rescue clause calls" do
      let(:program_text) { <<~RUBY }
        def run(n)
          code = proc { return 4 if n < 3; 2 }
          begin
            begin
              fail_first
            rescue FirstError
              show(code.call)
            end
          ensure
            begin
              fail_second
            rescue SecondError
              show(1)
            end
          end
          9
        end
        show(run(1))
        show(run(5))
      RUBY

      it { is_expected.to eq("1\n4\n2\n1\n9\n") }
    end

    context "with a return in a begin inside a rescue clause and exceptions in two outer ensure clauses" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              begin
                fail_first
              rescue FirstError
                begin
                  return n
                ensure
                  show(1)
                end
              end
            ensure
              begin
                fail_second
              rescue SecondError
                show(2)
              end
            end
          ensure
            begin
              fail_first
            ensure
              show(3)
            end
          end
        end
        begin
          run(5)
        rescue FirstError
          show(4)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end

    context "with a return in an ensure clause that ends an exception" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_first
            ensure
              return n
            end
          ensure
            begin
              fail_second
            ensure
              show(1)
            end
          end
        end
        begin
          run(5)
        rescue SecondError
          show(2)
        end
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a raise without arguments in the outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_first
            rescue FirstError
              return n
            end
          ensure
            begin
              fail_again
            rescue FirstError
              show(1)
            rescue RuntimeError
              show(2)
            end
          end
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with a method that a rescue clause calls and that raises the same exception in its outer ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_again
            rescue FirstError
              return n
            end
          ensure
            begin
              fail_again
            rescue FirstError
              show(1)
            rescue RuntimeError
              show(2)
            end
          end
        end
        begin
          fail_first
        rescue FirstError
          show(run(3))
        end
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a rescue clause that returns or raises its exception again" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              fail_first
            rescue FirstError
              return n if n < 4
              fail_again
            end
          ensure
            begin
              fail_second if n < 4
            rescue SecondError
              show(1)
            end
            show(2)
          end
        end
        show(run(3))
        begin
          run(5)
        rescue FirstError
          show(3)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n2\n3\n") }
    end

    context "with a rescue clause that raises its exception again before the outer ensure clause raises" do
      let(:program_text) { <<~RUBY }
        def run
          begin
            begin
              fail_first
            rescue FirstError
              fail_again
            end
          ensure
            show(1)
            begin
              fail_second
            rescue SecondError
              show(2)
            end
          end
        end
        run
      RUBY

      it { is_expected.to eq("1\nterminate called after throwing an instance of 'BareRuby::aot::FirstError_1*'\n") }
    end

    context "with a return in a rescue clause and an exception in the ensure clause of the same begin" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_first
          rescue FirstError
            return n
          ensure
            show(1)
            begin
              fail_second
            rescue SecondError
              show(2)
            end
          end
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("1\nterminate called after throwing an instance of 'BareRuby::aot::FirstError_1*'\n") }
    end

    context "with a return in a rescue clause inside another rescue clause" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            fail_first
          rescue FirstError
            begin
              begin
                fail_again
              rescue FirstError
                return n
              end
            ensure
              show(1)
              begin
                fail_second
              rescue SecondError
                show(2)
              end
            end
          end
        end
        show(run(3))
      RUBY

      it { is_expected.to eq("1\nterminate called after throwing an instance of 'BareRuby::aot::FirstError_1*'\n") }
    end
  end
end

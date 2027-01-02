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
      class Boom < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def held(n)
        yield(n)
      ensure
        show(n + 100)
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a method that calls itself with a block that breaks" do
      let(:program_text) { <<~RUBY }
        def visit(n)
          yield(n)
          visit(n + 1) { |x| break } if n < 1
        ensure
          show(n + 100)
        end
        visit(0) { |x| show(x) }
      RUBY

      it { is_expected.to eq("0\n101\n100\n") }
    end

    context "with a return from a method through a shared method" do
      let(:program_text) { <<~RUBY }
        def run(n)
          held(n) { return 5 if n < 1 }
          yield(n)
        end
        show(run(0) { |v| v + 20 })
        show(run(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("100\n5\n101\n21\n") }
    end

    context "with a return from a lambda through a shared method" do
      let(:program_text) { <<~RUBY }
        def run(n)
          show(lambda { held(n) { return 5 if n < 1; 3 }; 4 }.call)
          yield(n)
        end
        show(run(0) { |v| v + 20 })
        show(run(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("100\n5\n20\n101\n4\n21\n") }
    end

    context "with a break from a block in an ensure clause" do
      let(:program_text) { <<~RUBY }
        def outer(n)
          yield(n)
        ensure
          held(n + 50) { |a| break if n < 1; show(a) }
        end
        def run(n)
          outer(n) { return 5 if n < 1 }
          yield(n)
        end
        show(run(0) { |v| v + 20 })
        show(run(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("150\n5\n51\n151\n21\n") }
    end

    context "with an ensure clause that raises after a return" do
      let(:program_text) { <<~RUBY }
        def raising(n)
          begin
            yield(n)
          ensure
            boom if 0 < n
          end
        ensure
          show(n + 100)
        end
        def run(n)
          raising(n) { return 5 if n < 1; 3 }
          yield(n)
        rescue Boom
          7
        end
        show(run(0) { |v| v + 20 })
        show(run(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("100\n5\n101\n7\n") }
    end

    context "with an ensure clause with a block that raises after a return" do
      let(:program_text) { <<~RUBY }
        def raising(n)
          begin
            yield(n)
          ensure
            held(n) { boom if 0 < n }
          end
        ensure
          show(n + 200)
        end
        def run(n)
          raising(n) { return 5 if n < 1; 3 }
          yield(n)
        rescue Boom
          7
        end
        show(run(0) { |v| v + 20 })
        show(run(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("100\n200\n5\n101\n201\n7\n") }
    end

    context "with a break through a method called by super" do
      let(:program_text) { <<~RUBY }
        class Base
          def go(n)
            yield(n)
          ensure
            show(n + 100)
          end
        end
        class Derived < Base
          def go(n)
            super(n) { break if n < 1 }
            yield(n)
          end
        end
        show(Derived.new.go(0) { |v| v + 20 })
        show(Derived.new.go(1) { |v| v + 20 })
      RUBY

      it { is_expected.to eq("100\n20\n101\n21\n") }
    end

    context "with a break from a block in initialize" do
      let(:program_text) { <<~RUBY }
        class Box
          def initialize(n)
            held(n) { break if n < 1; 3 }
            @value = yield(n)
          end
          def value = @value
        end
        show(Box.new(0) { |v| v + 20 }.value)
        show(Box.new(1) { |v| v + 20 }.value)
      RUBY

      it { is_expected.to eq("100\n20\n101\n21\n") }
    end
  end
end

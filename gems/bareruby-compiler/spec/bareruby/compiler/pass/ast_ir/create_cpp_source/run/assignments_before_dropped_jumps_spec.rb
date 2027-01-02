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
      module Kernel
        def nil? = false
        def raise(...) = Primitive.raise_exception(...)
      end
      class Object < BasicObject
        include Kernel
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
      end
      class NilClass
        def nil? = true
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
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Boom < StandardError
      end
      def boom = raise(Boom)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a return of a block that the ensure clause of the method drops with another return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          y = 4
          swallow { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a return of a block that a break in an ensure clause drops" do
      let(:program_text) { <<~RUBY }
        def swallow
          while true
            begin
              yield
            ensure
              break
            end
          end
          1
        end
        def run
          y = 4
          swallow { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a return of a block that a next in an ensure clause drops before the block runs again" do
      let(:program_text) { <<~RUBY }
        def swallow
          i = 0
          while i < 2
            i = i + 1
            begin
              yield
            ensure
              next
            end
          end
          1
        end
        def run
          y = 4
          swallow { show(y); y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("4\nnil\nnil\n5\n") }
    end

    context "with an exception of a block that the ensure clause of the method drops with a return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          y = 4
          swallow { y = nil; boom }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with an exception of a block that the method rescues" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        rescue Boom
          1
        end
        def run
          y = 4
          swallow { y = nil; boom }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with an exception of a block that the caller of the method rescues" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def run
          y = 4
          begin
            pass { y = nil; boom }
          rescue Boom
            show(y)
          end
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\nnil\n5\n") }
    end

    context "with an exception of a block that makes the method run the block again" do
      let(:program_text) { <<~RUBY }
        def attempt
          tries = 0
          begin
            yield tries
          rescue Boom
            tries = tries + 1
            retry
          end
        end
        def run
          y = 4
          attempt { |tries| show(y); y = nil; boom if tries < 1 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("4\nnil\nnil\n5\n") }
    end

    context "with an ensure clause that drops the return of a block only on one path" do
      let(:program_text) { <<~RUBY }
        def swallow(dropping)
          yield
        ensure
          return 1 if dropping
        end
        def run(dropping)
          y = 4
          swallow(dropping) { y = nil; return 7 }
          show(y)
          5
        end
        show(run(false))
        show(run(true))
      RUBY

      it { expect(output).to eq("7\nnil\n5\n") }
    end

    context "with a block that returns on one path and is given to a method that drops the return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run(leaving)
          y = 4
          swallow { if leaving; y = nil; return 7; end; y = 6 }
          show(y)
          5
        end
        show(run(true))
        show(run(false))
      RUBY

      it { expect(output).to eq("nil\n5\n6\n5\n") }
    end

    context "with a return of a block that passes an ensure clause before another one drops it" do
      let(:program_text) { <<~RUBY }
        def swallow
          begin
            yield
          ensure
            show(9)
          end
        ensure
          return 1
        end
        def run
          y = 4
          swallow { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("9\nnil\n5\n") }
    end

    context "with a return of a block that a method between the caller and the yield drops" do
      let(:program_text) { <<~RUBY }
        def pass = yield
        def swallow
          pass { yield }
        ensure
          return 1
        end
        def run
          y = 4
          swallow { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a return of a block that the innermost run of a recursive method drops" do
      let(:program_text) { <<~RUBY }
        def swallow(depth)
          return swallow(depth - 1) { yield } if 0 < depth

          begin
            yield
          ensure
            return 1
          end
        end
        def run
          y = 4
          swallow(2) { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a return of a block that the method super calls drops" do
      let(:program_text) { <<~RUBY }
        class Upper
          def swallow
            yield
          ensure
            return 1
          end
        end
        class Lower < Upper
          def swallow
            super
            2
          end
        end
        def run
          y = 4
          Lower.new.swallow { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a return of a block that initialize drops" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def initialize
            while true
              begin
                yield
              ensure
                break
              end
            end
          end
        end
        def run
          y = 4
          Keeper.new { y = nil; return 7 }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with an exception of a block that the initialize of another exception calls" do
      let(:program_text) { <<~RUBY }
        class Failure < StandardError
          def initialize = $kept.call
        end
        def swallow
          $kept = proc { yield }
          begin
            raise Failure
          rescue Boom
            1
          end
        end
        def run
          y = 4
          swallow { y = nil; boom }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with an exception of a block that the to_s of an interpolated object calls" do
      let(:program_text) { <<~'RUBY' }
        class Text
          def to_s
            $kept.call
            "text"
          end
        end
        def swallow
          $kept = proc { yield }
          begin
            "#{Text.new}"
            1
          rescue Boom
            1
          end
        end
        def run
          y = 4
          swallow { y = nil; boom }
          show(y)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\n5\n") }
    end

    context "with a narrowed variable that a block assigns before a dropped return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run(y)
          if y
            swallow { y = nil; return 7 }
            show(y)
          end
          if y.nil?
            swallow { y = 6; return 7 }
            show(y)
          end
          5
        end
        show(run(4))
      RUBY

      it { expect(output).to eq("nil\n6\n5\n") }
    end

    context "with a Proc that a block replaces before a dropped return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run(n)
          value = proc { 4 }
          swallow { value = proc { n }; return 7 }
          show(value.call)
          5
        end
        show(run(8))
      RUBY

      it { expect(output).to eq("8\n5\n") }
    end

    context "with rescue and ensure clauses that read a variable after a dropped return" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          y = 4
          begin
            swallow { y = nil; return 7 }
            boom
          rescue Boom
            show(y)
          ensure
            show(y)
          end
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("nil\nnil\n5\n") }
    end

    context "with two blocks given to one method that drops their returns" do
      let(:program_text) { <<~RUBY }
        def swallow
          yield
        ensure
          return 1
        end
        def run
          y = 4
          z = 4
          swallow { z = nil; return 7 }
          swallow { return 8 }
          show(y + 1)
          show(z)
          5
        end
        show(run)
      RUBY

      it { expect(output).to eq("5\nnil\n5\n") }
    end
  end
end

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
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      def keep(&block) = block
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a block in a global variable that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        def outer(a)
          $k = keep { |y| return y + 40 } if a < 1
          begin
            if a < 1 then outer(a + 1) else $k.call(a) end
            show(100)
          ensure
            show(a + 10)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a block in an instance variable that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        class Runner
          def outer(a)
            @k = keep { |y| return y + 40 } if a < 1
            begin
              if a < 1 then outer(a + 1) else @k.call(a) end
            ensure
              show(a + 10)
            end
            5
          end
        end
        show(Runner.new.outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a block in a class variable that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        class Runner
          @@k = nil
          def outer(a)
            @@k = keep { |y| return y + 40 } if a < 1
            begin
              if a < 1 then outer(a + 1) else @@k.call(a) end
            ensure
              show(a + 10)
            end
            5
          end
        end
        show(Runner.new.outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a block in a constant that returns from an earlier run of the lambda" do
      let(:program_text) { <<~RUBY }
        $l = ->(a) {
          K = keep { |y| return y + 40 } if a < 1
          begin
            if a < 1 then $l.call(a + 1) else K.call(a) end
          ensure
            show(a + 10)
          end
          5
        }
        show($l.call(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a block in an array element that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        $ks = [keep { |y| y }]
        def outer(a)
          $ks[0] = keep { |y| return y + 40 } if a < 1
          begin
            if a < 1 then outer(a + 1) else $ks[0].call(a) end
          ensure
            show(a + 10)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a yield to a stored block that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        def yielding(value) = yield(value)
        def outer(a)
          $k = keep { |y| return y + 40 } if a < 1
          begin
            if a < 1 then outer(a + 1) else yielding(a, &$k) end
          ensure
            show(a + 10)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a stored block that returns through the runs of two methods that call each other" do
      let(:program_text) { <<~RUBY }
        def first(a)
          $k = keep { |y| return y + 40 } if a < 1
          begin
            second(a + 1)
          ensure
            show(a + 10)
          end
          5
        end
        def second(a)
          if a < 2 then first(a) else $k.call(a) end
        ensure
          show(a + 20)
        end
        show(first(0))
      RUBY

      it { is_expected.to eq("22\n11\n21\n10\n42\n") }
    end

    context "with a stored block that the method of the superclass calls" do
      let(:program_text) { <<~RUBY }
        class Base
          def outer(a) = $k.call(a)
        end
        class Derived < Base
          def outer(a)
            $k = keep { |y| return y + 40 } if a < 1
            begin
              if a < 1 then outer(a + 1) else super end
            ensure
              show(a + 10)
            end
            5
          end
        end
        show(Derived.new.outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a stored block that returns through nested ensure clauses" do
      let(:program_text) { <<~RUBY }
        def outer(a)
          $k = keep { |y| return y + 40 } if a < 1
          begin
            begin
              if a < 1 then outer(a + 1) else $k.call(a) end
            ensure
              show(a + 10)
            end
          ensure
            show(a + 20)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("11\n21\n10\n20\n41\n") }
    end

    context "with a stored block that returns from an earlier run of a lambda" do
      let(:program_text) { <<~RUBY }
        def run
          $l = ->(a) {
            $k = keep { |y| return y + 40 } if a < 1
            begin
              if a < 1 then $l.call(a + 1) else $k.call(a) end
            ensure
              show(a + 10)
            end
            5
          }
          show($l.call(0))
          6
        end
        show(run)
      RUBY

      it { is_expected.to eq("11\n10\n41\n6\n") }
    end

    context "with a block in a variable outside the lambda that returns from an earlier run of the lambda" do
      let(:program_text) { <<~RUBY }
        def run
          k = nil
          l = nil
          l = ->(a) {
            k = keep { |y| return y + 40 } if a < 1
            begin
              if a < 1 then l.call(a + 1) else k.call(a) end
            ensure
              show(a + 10)
            end
            5
          }
          show(l.call(0))
          6
        end
        show(run)
      RUBY

      it { is_expected.to eq("11\n10\n41\n6\n") }
    end

    context "with a block in an instance variable of the receiver that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(k) = @k = k
          def outer(a)
            k = @k
            holder = Holder.new(keep { |y| return y + 40 })
            begin
              if a < 1 then holder.outer(a + 1) else k.call(a) end
            ensure
              show(a + 10)
            end
            5
          end
        end
        show(Holder.new(keep { |y| y }).outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n41\n") }
    end

    context "with a block passed to a parameter of a lambda that returns from an earlier run of the lambda" do
      let(:program_text) { <<~RUBY }
        def run
          l = nil
          l = ->(a, k) {
            j = keep { |y| return y + 40 }
            begin
              if a < 1 then l.call(a + 1, j) else k.call(a) end
            ensure
              show(a + 10)
            end
            5
          }
          show(l.call(0, keep { |y| y }))
          6
        end
        show(run)
      RUBY

      it { is_expected.to eq("11\n10\n41\n6\n") }
    end

    context "with a block that is the receiver of the later runs and returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        class Proc
          def again(a)
            k = keep { |y| return y + 40 }
            begin
              if a < 3 then k.again(a + 1) else call(a) end
            ensure
              show(a + 10)
            end
            5
          end
        end
        show(keep { |y| y }.again(0))
      RUBY

      it { is_expected.to eq("13\n12\n11\n10\n5\n") }
    end

    context "with a default value of a stored block that returns from an earlier run of the method" do
      let(:program_text) { <<~RUBY }
        def outer(a)
          $k = proc { |y = (return 40 if a < 5)| show(9) } if a < 1
          begin
            if a < 1 then outer(a + 1) else $k.call end
          ensure
            show(a + 10)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("11\n10\n40\n") }
    end

    context "with a call in an ensure clause whose block returns while a break ends the method" do
      let(:program_text) { <<~RUBY }
        def run(n)
          begin
            begin
              yield(n)
            ensure
              show(n + 10)
              run(n + 2) { |x| show(x + 50); return 7 } if n < 2
            end
          ensure
            show(n + 20)
          end
          3
        end
        run(0) { |x| show(x) }
        run(1) { |x| show(x); break }
      RUBY

      it { is_expected.to eq("0\n10\n52\n12\n22\n20\n1\n11\n53\n13\n23\n21\n") }
    end

    context "with a stored block that assigns nil to a variable that the ensure clause reads and returns" do
      let(:program_text) { <<~RUBY }
        def outer(a)
          x = 1
          if a < 1
            $k = keep do |y|
              x = nil
              return y + 40
            end
          end
          begin
            if a < 1 then outer(a + 1) else $k.call(a) end
          ensure
            show(x)
          end
          5
        end
        show(outer(0))
      RUBY

      it { is_expected.to eq("1\nnil\n41\n") }
    end

    context "with blocks passed on that assign nil to a variable of each run and return in some runs" do
      let(:program_text) { <<~RUBY }
        def outer(a)
          x = 1
          begin
            if a < 3
              outer(a + 1) do |y|
                if y < 9
                  x = nil
                  return 7
                end
                show(y)
              end
              show(200)
            else
              yield(a)
            end
          ensure
            show(a)
            show(x)
          end
          3
        end
        show(outer(0) { |y| show(y) })
      RUBY

      it { is_expected.to eq("3\n1\n2\nnil\n200\n1\n1\n200\n0\n1\n3\n") }
    end
  end
end

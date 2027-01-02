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

    context "with jumps through methods that pass on their block" do
      let(:program_text) { <<~RUBY }
        def pass(n, &b)
          r = give(n, &b)
          show(98)
          r
        end
        def again(n, &b)
          c = b
          pass(n) { |x| yield x }
          pass(n, &c)
        end
        def find(k)
          again(k) { |x| return x + 10 if x == 1; x }
          0
        end
        show(find(1))
        show(find(2))
        show(again(3) { |x| break x + 20 })
      RUBY

      it { is_expected.to eq("11\n99\n98\n99\n98\n0\n23\n") }
    end

    context "with a block that one of two calls of the same method jumps out of" do
      let(:program_text) { <<~RUBY }
        def pass(n, &b) = give(n, &b)
        def plain(n) = pass(n) { |x| x + 1 }
        def find(n)
          pass(n) { |x| return x + 50 }
          0
        end
        show(plain(1))
        show(find(2))
        show(plain(3))
      RUBY

      it { is_expected.to eq("99\n2\n52\n99\n4\n") }
    end

    context "with & that passes one of two procs" do
      let(:program_text) { <<~RUBY }
        def pick(k)
          a = proc { |x| return x + 100 if x == k; x }
          b = proc { |x| return x + 200 if x == k; x + 5 }
          show(give(1, &(k < 5 ? a : b)))
          give(7, &(k < 5 ? b : a))
        end
        show(pick(1))
        show(pick(7))
        show(pick(3))
      RUBY

      it { is_expected.to eq("101\n99\n6\n107\n99\n1\n99\n12\n") }
    end

    context "with supers that hand on the block or give another one" do
      let(:program_text) { <<~RUBY }
        class Base
          def go(n) = yield(n)
        end
        class Child < Base
          def go(n, &b)
            show(super(n) { |x| break 70 if x == 3; b.call(x) })
            super
          end
        end
        def run(k) = Child.new.go(k) { |x| return 80 if x == 2; break 81 if x == 4; x }
        show(run(1))
        show(run(2))
        show(run(3))
        show(run(4))
      RUBY

      it { is_expected.to eq("1\n1\n80\n70\n3\n81\n") }
    end

    # One C++ function of initialize runs both blocks.
    context "with new that is called with a block that jumps and with one that does not" do
      let(:program_text) { <<~RUBY }
        class Item
          def initialize(n)
            yield(n)
            show(9)
          end
        end
        def make(k)
          Item.new(k) { |x| show(x) }
          Item.new(k + 1) { |x| return x + 50 if x == 2; show(x) }
          0
        end
        show(make(1))
        show(make(2))
      RUBY
      let(:checked_calls) { files.fetch("main.cpp").scan(/new_\d+\([^\n]*\n *if \(::BareRuby::jump\.target != 0\)/) }

      it { is_expected.to eq("1\n9\n52\n2\n9\n3\n9\n0\n") }
      it { expect(checked_calls.size).to eq(1) }
    end

    context "with jumps out of the calls inside expressions" do
      let(:program_text) { <<~RUBY }
        class Array
          def [](i) = Primitive.array_element(i)
        end
        def same(n, &b)
          show(n)
          b.call(n)
        end
        def add(a, b) = a + b
        def run(k)
          return 1 if same(1) { |x| return 11 if x == k; false }
          while same(2) { |x| return 12 if x == k; false }
            show(0)
          end
          a = same(3) { |x| return 13 if x == k; true } && same(4) { |x| return 14 if x == k; false }
          b = a ? 0 : same(5) { |x| break 15 if x == k; 50 }
          c = [same(6) { |x| return 16 if x == k; 1 }, same(7) { |x| break 17 if x == k; 2 }]
          d = nil
          d ||= same(8) { |x| return 18 if x == k; 3 }
          show(b + c[0] + c[1] + (d || 0))
          add(same(9) { |x| break 19 if x == k; 1 }, same(10) { |x| return 30 if x == k; 1 })
        end
        i = 1
        while i < 12
          show(run(i))
          i = i + 1
        end
      RUBY

      # Each line is the output of one run.
      let(:expected_text) { <<~TEXT }
        1 11
        1 2 12
        1 2 3 13
        1 2 3 4 14
        1 2 3 4 5 6 7 8 21 9 10 2
        1 2 3 4 5 6 16
        1 2 3 4 5 6 7 8 71 9 10 2
        1 2 3 4 5 6 7 8 18
        1 2 3 4 5 6 7 8 56 9 10 20
        1 2 3 4 5 6 7 8 56 9 10 30
        1 2 3 4 5 6 7 8 56 9 10 2
      TEXT

      it { expect(output.split).to match(expected_text.split) }
    end

    context "with jumps out of calls on a receiver that may be nil" do
      let(:program_text) { <<~RUBY }
        class Item
          def go(n, &b)
            yield(n)
            yield(n + 1) + 1
          end
        end
        def run(item, k)
          r = item&.go(k) { |x| return 70 if x == 1; break 80 if x == 3; x }
          show(r ? r : 0)
          60
        end
        show(run(Item.new, 1))
        show(run(Item.new, 2))
        show(run(Item.new, 5))
        show(run(nil, 5))
      RUBY

      it { is_expected.to eq("70\n80\n60\n7\n60\n0\n60\n") }
    end

    context "with a jump out of to_s in an interpolated string" do
      let(:program_text) { <<~'RUBY' }
        class String
        end
        class Item
          def initialize(action)
            @action = action
          end
          def to_s
            @action.call(1)
            "item"
          end
        end
        def run(k)
          item = Item.new(proc { |x| return x + 10 if x == k; show(x) })
          "<#{item}>" ? 5 : 6
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("11\n1\n5\n") }
    end

    context "with jumps through ensure clauses and rescue clauses" do
      let(:program_text) { <<~RUBY }
        def guard(n)
          yield n
          yield n + 1
          0
        rescue StandardError
          show(1000)
          0
        ensure
          show(50)
        end
        def pass(n, &b)
          guard(n, &b)
        ensure
          show(60)
        end
        def find(k)
          begin
            pass(1) do |x|
              begin
                return x + 10 if x == k
              ensure
                show(40)
              end
            end
          ensure
            show(70)
          end
          9
        end
        show(find(1))
        show(find(5))
        show(pass(2) { |x| break x + 20 if x == 3 })
      RUBY

      it { is_expected.to eq("40\n50\n60\n70\n11\n40\n40\n50\n60\n70\n9\n50\n60\n23\n") }
    end

    context "with return through the ensure clause of a proc called with one argument and with two" do
      let(:program_text) { <<~RUBY }
        def find(k)
          f = proc do |a, b = 5|
            twice(a) { |x| return x if x == k }
            show(b)
          ensure
            show(9)
          end
          f.call(1)
          f.call(3, 6)
          0
        end
        show(find(4))
      RUBY

      it { is_expected.to eq("5\n9\n9\n4\n") }
    end

    context "with jumps in ensure clauses that take the place of a waiting jump" do
      let(:program_text) { <<~RUBY }
        def replace
          twice(1) { |x| begin; return 1; ensure; return 2; end }
          3
        end
        def cancel
          i = 0
          while i < 3
            i = i + 1
            begin
              twice(i) { |x| return x }
            ensure
              break if i == 1
            end
          end
          5
        end
        def keep
          twice(1) do |x|
            begin
              return 6
            ensure
              show(twice(7) { |y| begin; return 8; ensure; break y; end })
            end
          end
          9
        end
        show(replace)
        show(cancel)
        show(keep)
      RUBY

      it { is_expected.to eq("2\n5\n7\n6\n") }
    end

    context "with return and break in blocks of recursive methods" do
      let(:program_text) { <<~RUBY }
        def walk(n, &b)
          if n == 0
            b.call(9)
            return 50
          end
          r = walk(n + -1) { |x| return n if n == 2; b.call(x) }
          show(1000 + r)
          r + n
        end
        def nest(n)
          return yield(n) if n < 1
          r = nest(n + -1) { |x| break 70 + n if n == 1; yield x }
          show(r)
          r + 1
        end
        show(walk(3) { |x| show(x) })
        show(nest(3) { |x| x })
      RUBY

      it { is_expected.to eq("1002\n5\n71\n72\n73\n74\n") }
    end

    context "with a jump to a call that may have ended" do
      let(:program_text) { <<~RUBY }
        def keep(&b)
          $kept = b
          0
        end
        def run(k)
          keep { return 5 }
          $kept.call if k == 1
          6
        end
        show(run(1))
        show(run(2))
        begin
          $kept.call
        rescue LocalJumpError
          show(1)
        end
        show(run(1))
      RUBY

      it { is_expected.to eq("5\n6\n1\n5\n") }
    end

    context "with break to a call that may have ended" do
      let(:program_text) { <<~RUBY }
        def hold(k, &b)
          $kept = b
          b.call(k) if k == 1
          0
        end
        def run(k)
          hold(k) { |x| break x + 20 }
        end
        show(run(1))
        show(run(2))
        begin
          $kept.call(3)
        rescue LocalJumpError
          show(4)
        end
      RUBY

      it { is_expected.to eq("21\n0\n4\n") }
    end

    context "with return that no call of its method can wait for" do
      let(:program_text) { <<~RUBY }
        def keep(&b)
          $kept = b
          0
        end
        def run = keep { return 5 }
        run
        $kept.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:45: unexpected return") }
    end

    context "with break that no call that takes its block can wait for" do
      let(:program_text) { <<~RUBY }
        def keep(&b)
          $kept = b
          0
        end
        keep { break }
        $kept.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:45: break from proc-closure") }
    end

    context "with return in a block of the program" do
      let(:program_text) { <<~RUBY }
        def pass(n, &b)
          give(n, &b)
        ensure
          show(50)
        end
        begin
          pass(1) { |x| show(x); return }
          show(2)
        rescue LocalJumpError
          show(3)
        ensure
          show(4)
        end
        show(5)
      RUBY

      it { is_expected.to eq("1\n50\n4\n") }
    end

    context "with return in a block of the body of a class" do
      let(:program_text) { <<~RUBY }
        class Item
          give(1) { |x| show(x); return }
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:42: unexpected return") }
    end
  end
end

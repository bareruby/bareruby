# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:files) { described_class.new(bareruby_ast).run.result }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(converted_ast).run.result }

    context "with Procs" do
      let(:proc_prelude) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        module Kernel
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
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
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Kernel::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
        bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      CPP

      context "with a proc and a lambda in local variables" do
        let(:source) { <<~RUBY }
          #{proc_prelude}t = 1
          f = proc do |x|
            t = t + x
            t
          end
          g = lambda { |x| x + 1 }
          proc { 9 }
          f.call(2)
          show(f.call(3))
          show(t)
          show(g.call(f.call(4)))
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Environment_1;
          struct Object {};
          struct Environment_1 {
            int32_t t_6{};
          };
          int32_t call_2(::BareRuby::Proc, int32_t);
          int32_t call_3(::BareRuby::Proc, int32_t);
          int32_t block_4(::BareRuby::aot::Environment_1*, int32_t);
          int32_t block_5(int32_t);
          int32_t call_2(::BareRuby::Proc self_7, int32_t forwarded_8) {
            return ::BareRuby::aot::block_4(static_cast<::BareRuby::aot::Environment_1*>(self_7.environment), forwarded_8);
          }
          int32_t call_3(::BareRuby::Proc self_9, int32_t forwarded_10) {
            return ::BareRuby::aot::block_5(forwarded_10);
          }
          int32_t block_4(::BareRuby::aot::Environment_1* environment_11, int32_t x_12) {
            int32_t arg_13{};
            int32_t arg_14{};
            environment_11->t_6 = (arg_13 = environment_11->t_6, arg_14 = x_12, \
          ::BareRuby::Integer::plus(arg_13, arg_14));
            return environment_11->t_6;
          }
          int32_t block_5(int32_t x_15) {
            return ::BareRuby::Integer::plus(x_15, 1);
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_16{&main_object};
              ::BareRuby::Proc f_17{};
              ::BareRuby::Proc g_18{};
              ::BareRuby::Proc arg_20{};
              int32_t arg_21{};
              ::BareRuby::aot::Environment_1 region_19{};
              region_19 = ::BareRuby::aot::Environment_1{};
              region_19.t_6 = 1;
              f_17 = ::BareRuby::Proc{1, &region_19};
              g_18 = ::BareRuby::Proc{2, nullptr};
              ::BareRuby::aot::call_2(f_17, 2);
              ::BareRuby::Kernel::show(::BareRuby::aot::call_2(f_17, 3));
              ::BareRuby::Kernel::show(region_19.t_6);
              ::BareRuby::Kernel::show((arg_20 = g_18, arg_21 = ::BareRuby::aot::call_2(f_17, 4), \
          ::BareRuby::aot::call_3(arg_20, arg_21)));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n6\n11\n") }
      end

      context "with lambdas that take default values and keywords" do
        let(:source) { <<~RUBY }
          #{proc_prelude}n = 1
          f = -> { n }
          g = ->(a, b = a + 8) { a + b }
          h = lambda { |a, k: (a + n)| a + k }
          show(f.call)
          show(g.call(1))
          show(g.call(1, 2))
          show(h.call(5))
          show(h.call(5, k: 7))
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n10\n3\n11\n12\n") }
      end

      context "with an array passed to lambdas and to a proc that take two parameters" do
        let(:source) { <<~RUBY }
          #{proc_prelude}class Array
            def [](i) = Primitive.array_element(i)
          end
          f = ->(a, b = 9) { a[1] + b }
          g = lambda { |a, b = 9| a[1] + b }
          h = proc { |a, b = 9| a + b }
          show(f.call([1, 2]))
          show(g.call([1, 2]))
          show(h.call([1, 2]))
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("11\n11\n3\n") }
      end

      context "with calls of a proc that pass more and fewer arguments than it takes" do
        let(:source) { <<~RUBY }
          #{proc_prelude}def count(v)
            show(v)
            v
          end
          f = proc { |a, b| b ? a : 9 }
          show(f.call(count(1), count(2), count(3)))
          show(f.call(4))
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n3\n1\n9\n") }
      end

      context "with a call that reaches one of several literals" do
        let(:source) { <<~RUBY }
          #{proc_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class ArgumentError < StandardError
          end
          def count(v)
            show(v)
            v
          end
          def try(f)
            f.call(count(1))
          rescue ArgumentError
            7
          end
          f = proc { |a, b = 5| a + b }
          show(try(f))
          f = ->(a, b) { a } if 0 < 1
          show(try(f))
          f = ->(a, b = nil) { b ? 4 : nil } if 1 < 0
          show(f.call(3, 4) ? 8 : 9)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n6\n1\n7\n8\n") }
      end

      context "with procs made from blocks passed with &" do
        let(:source) { <<~RUBY }
          #{proc_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class ArgumentError < StandardError
          end
          class Array
            def [](i) = Primitive.array_element(i)
          end
          def keep(&b) = b
          def make(&b) = proc(&b)
          def try(f)
            proc(&f).call([1, 2])
          rescue ArgumentError
            7
          end
          show(make { |x| x + 1 }.call(2))
          show(proc(&->(a, b = 9) { a[1] + b }).call([1, 2]))
          f = keep { |a, b| b ? a + b : 0 }
          show(try(f))
          f = nil if 0 < 1
          show(try(f))
          begin
            proc(&f)
          rescue ArgumentError
            show(8)
          end
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n11\n3\n7\n8\n") }
      end

      context "with Procs kept in an instance variable, a constant, a global variable and an array" do
        let(:source) { <<~RUBY }
          #{proc_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class NameError < StandardError
          end
          class NoMethodError < NameError
          end
          class Button
            def initialize = @handler = nil
            def on(&b)
              @handler = b
              nil
            end
            def press(n) = @handler&.call(n)
            def press!(n) = @handler.call(n)
          end
          class Array
            def [](i) = Primitive.array_element(i)
          end
          ADD = ->(x) { x + 100 }
          $add = proc { |x| x + 200 }
          adds = [->(x) { x + 300 }, ->(x) { x + 400 }]
          t = 0
          b = Button.new
          b.press(1)
          begin
            b.press!(1)
          rescue NoMethodError
            show(7)
          end
          b.on do |v|
            t = t + v
            nil
          end
          b.press(4)
          b.press!(5)
          show(t)
          show(ADD.call(1))
          show($add.call(1))
          show(adds[0].call(1))
          show(adds[1].call(1))
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n9\n101\n201\n301\n401\n") }
      end

      context "with lambdas passed with & to methods that yield" do
        let(:source) { <<~RUBY }
          #{proc_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class ArgumentError < StandardError
          end
          class Array
            def [](i) = Primitive.array_element(i)
          end
          def one(&b) = yield([1, 2])
          def try(&b)
            yield([1, 2])
          rescue ArgumentError
            7
          end
          show(one(&->(a) { a[1] }))
          show(one(&->(a, b = 9) { a[1] + b }))
          f = ->(a, b) { a }
          f = proc { |a, b| a + b } if 1 < 0
          show(try(&f))
          f = proc { |a, b| a + b } if 0 < 1
          show(try(&f))
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n11\n7\n3\n") }
      end

      context "with Procs called after the call that made them returns" do
        let(:source) { <<~RUBY }
          #{proc_prelude}class Counter
            attr_reader :count
            def initialize(count) = @count = count
            def adder = ->(x) { @count = @count + x }
          end
          def add(n) = ->(x) { x + n }
          def pair = ->(x) { ->(y) { x + y } }
          def counting
            c = Counter.new(0)
            -> { c.adder.call(1) }
          end
          a = add(3)
          b = add(10)
          show(a.call(1))
          show(b.call(1))
          p = pair.call(1)
          q = pair.call(5)
          show(p.call(1))
          show(q.call(1))
          c = Counter.new(20)
          c.adder.call(2)
          show(c.count)
          d = counting
          e = counting
          d.call
          show(d.call)
          show(e.call)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n11\n2\n6\n22\n2\n1\n") }
      end

      context "with Procs that raise and rescue exceptions" do
        let(:source) { <<~RUBY }
          #{proc_prelude}module Kernel
            def raise(c) = Primitive.raise_exception(c)
          end
          class Exception
            def initialize = nil
          end
          class Low < Exception
          end
          class High < Exception
          end
          def guard(f, n)
            f.call(n)
          rescue Low
            100
          end
          f = ->(x) { x < 3 ? raise(Low) : x }
          show(guard(f, 5))
          show(guard(f, 1))
          g = proc do |x|
            raise(High) if x < 1
            f.call(x)
          rescue Low
            200
          end
          show(g.call(2))
          begin
            guard(g, 0)
          rescue High
            show(300)
          end
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5\n100\n200\n300\n") }
      end

      context "with Procs that no call runs" do
        let(:source) { <<~RUBY }
          #{proc_prelude}class Array
            def [](i) = Primitive.array_element(i)
          end
          class Button
            def on(&b) = @handler = b
            def handler = @handler
          end
          def add(n) = ->(x) { x + n }
          def id(f) = f
          f = proc { |x| x }
          $f = ->(x) { x }
          show($f ? 1 : 2)
          fs = [->(x) { x }, add(1)]
          show(fs[0] ? 1 : 2)
          show(fs[1] ? 1 : 2)
          show(fs[2] ? 1 : 2)
          b = Button.new
          b.on { |x| x }
          show(b.handler ? 1 : 2)
          show(id(f) ? 1 : 2)
          f = nil if 0 < 1
          show(f ? 1 : 2)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n1\n1\n2\n1\n1\n2\n") }
      end

      context "with a proc whose only call never runs and passes a keyword it does not take" do
        let(:source) { <<~RUBY }
          #{proc_prelude}f = proc { |x| x }
          show(f ? 1 : 2)
          f.call(1, k: 2) if false
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n") }
      end

      context "with a proc that no call runs and that keeps arrays of its parameter in variables outside it" do
        let(:source) { <<~RUBY }
          #{proc_prelude}class Array
            def [](i) = Primitive.array_element(i)
            def []=(i, v)
              Primitive.array_store(i, v)
            end
          end
          a = nil
          b = [nil]
          $c = nil
          f = proc do |x|
            a = [x]
            b[0] = [x]
            $c = [[x]]
          end
          show(f ? 1 : 2)
          show(a ? 1 : 2)
          show(b[0] ? 1 : 2)
          show($c ? 1 : 2)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n2\n2\n") }
      end
    end
  end
end

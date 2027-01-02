# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:main_source) { files.fetch("main.cpp") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/blocks", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with calls with a block that are not expanded" do
      let(:block_prelude) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        module Kernel
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Object < BasicObject
          include Kernel
        end
        class Class
          def new(...) = Primitive.new_instance(...)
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

      context "with blocks that capture nothing and yields with more arguments than the block takes" do
        let(:fixture) { "blocks_that_capture_nothing_and_take_fewer_arguments" }

        let(:proc_text) { <<~CPP }
          #pragma once
          #include <cstdint>
          namespace BareRuby {
          struct Proc {
            int32_t literal;
            void* environment;
          };
          }
        CPP

        it { is_expected.to eq(expected_source) }
        it { expect(files.fetch("proc.hpp")).to eq(proc_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n8\n6\n") }
      end

      context "with blocks that share the variables of the program, a method and a block around them and self" do
        let(:fixture) { "blocks_that_share_variables_and_self" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5\n6\n6\n18\n") }
      end

      context "with blocks that expand calls on self" do
        let(:fixture) { "blocks_that_expand_calls_on_self" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n4\n2\n3\n2\n3\n") }
      end

      context "with a block that uses an instance variable and expands a call on an instance of another class" do
        let(:fixture) { "block_that_uses_instance_variable_and_expands_call" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n8\n6\n9\n") }
      end

      context "with yields that pass fewer arguments than the block takes and keywords" do
        let(:fixture) { "yields_that_pass_fewer_arguments_and_keywords" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("112\n7\n103\n27\n") }
      end

      context "with yields of an array to blocks that take its elements" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Array
            def [](i) = Primitive.array_element(i)
          end
          def pair(v) = block_given? ? yield(v) : 0
          def maybe(v) = block_given? ? yield(v) : 0
          def rest(v) = block_given? ? yield(v) : 0
          def comma(v) = block_given? ? yield(v) : 0
          def whole(v) = block_given? ? yield(v) : 0
          show(pair([1, 2]) { |a, b, c| c ? 0 : (a || 0) + (b || 0) })
          show(maybe([5]) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(maybe(nil) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(maybe([]) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(rest([10, 20]) { |a, b = 5, c| (a || 0) + (b || 0) + (c || 0) })
          show(rest([10, 20, 30, 40]) { |a, b = 5, c| (a || 0) + (b || 0) + (c || 0) })
          show(comma([6, 7]) { |a,| a || 0 })
          show(whole([8, 9]) { |a| a[1] || 0 })
          v = nil
          v = [5] if rest([1]) { |a, b| 0 } < 0
          show(maybe(v) { |a = 7, b = 8| a ? 1 : b })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n13\n8\n15\n35\n60\n6\n9\n8\n") }
      end

      context "with yields of an array that may be nil to a block with default values and one without at its end" do
        let(:fixture) { "yields_of_array_that_may_be_nil" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("8\n13\n") }
      end

      context "with yields that call one of several blocks" do
        let(:fixture) { "yields_that_call_one_of_several_blocks" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n3\n2\n7\n3\n3\n4\n") }
      end

      context "with methods that pass on, reassign and return their blocks" do
        let(:fixture) { "methods_that_pass_on_reassign_and_return_their_blocks" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n26\n10\n-1\n") }
      end

      context "with methods that forward their block to a call with ..." do
        let(:source) { <<~RUBY }
          #{block_prelude}def go(n) = yield(n)
          def maybe(n, by: 1) = block_given? ? yield(n + by) : -1
          def forward(...) = go(...)
          def again(...) = forward(...)
          def after(n, ...) = maybe(n, ...)
          def nested(...) = go(5) { |x| x + maybe(...) }
          def keep(&b) = b
          v = 10
          show(forward(1) { |x| x + 1 })
          show(again(2) { |x| x + v })
          show(after(3, by: 4) { |x| x + 20 })
          show(after(3) { |x| x + 30 })
          show(after(3))
          show(after(3, &nil))
          show(after(3, &keep { |x| x + 40 }))
          show(nested(6) { |x| x + 50 })
          forward(7) { |x| v = x }
          show(v)
        RUBY

        let(:expected_text) { "2\n12\n27\n34\n-1\n-1\n44\n62\n7\n" }

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
      end

      context "with block_given? in methods that never run their block" do
        let(:source) { <<~RUBY }
          #{block_prelude}def given(&b) = block_given? ? 1 : 2
          def skip
            return 3 unless block_given?
            yield 1 if false
            4
          end
          show(given { |x| x })
          show(given)
          show(skip { |x| x })
          show(skip)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n4\n3\n") }
      end

      context "with blocks given to new" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Count
            def initialize(n, by: 1)
              @value = block_given? ? yield(n + by) : -1
            end
            def value = @value || 0
          end
          class Twice < Count
            def initialize(...)
              super(...)
              @twice = value + value
            end
            def twice = @twice || 0
          end
          class Handler
            def initialize(&block) = @block = block
            def call(n) = go(n, &@block)
            def go(n) = block_given? ? yield(n) : -1
          end
          def make(n) = Handler.new { |x| x + n }
          v = 10
          show(Count.new(1) { |x| x + 5 }.value)
          show(Count.new(2, by: 3) { |x| x + v }.value)
          show(Count.new(3).value)
          show(Count.new(3, &nil).value)
          show(Twice.new(4) { |x| x + v }.twice)
          Count.new(6) { |x| v = x }
          show(v)
          first = make(100)
          second = make(200)
          show(first.call(1))
          show(second.call(2))
          show(Handler.new.call(3))
        RUBY

        let(:expected_text) { "7\n15\n-1\n-1\n30\n7\n101\n202\n-1\n" }

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
      end

      context "with yields to blocks that take a block parameter" do
        let(:source) { <<~RUBY }
          #{block_prelude}def inlined = yield(1)
          def kept(&b) = yield(2)
          def array = yield([3, 4])
          show(inlined { |x, &b| b ? 100 : x })
          show(kept { |x, &b| b ? 100 : x })
          show(kept(&->(x, &b) { b ? 100 : x + 10 }))
          show(array { |x, y, &b| b ? 100 : x + y })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n12\n7\n") }
      end

      context "with yields to a block that may be nil or require a keyword" do
        let(:source) { <<~RUBY }
          #{block_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class ArgumentError < StandardError
          end
          class LocalJumpError < StandardError
          end
          def keep(&b) = b
          def named(&b) = yield(1, y: 2)
          def given(&b)
            b = nil if 0 < 1
            block_given? ? 1 : 2
          end
          def later(n, &b)
            m = 0
            again(n) do |x|
              b = nil if x < 9
              m = (b ? 100 : 200) + yield(x)
              nil
            end
            m
          end
          def again(n)
            yield n if block_given?
            nil
          end
          def run(n, &b)
            yield(show(n))
          rescue LocalJumpError
            3
          rescue ArgumentError
            4
          end
          k = keep { |x, y: 1| x ? 5 : y }
          k = nil if 0 < 1
          show(run(6, &k))
          show(given(&k))
          k = keep { |x, y:| 7 } if 0 < 1
          show(run(8, &k))
          show(given(&k))
          show(named(&k))
          show(later(9) { |x| x + 1 })
          show(later(1) { |x| x + 1 })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n3\n2\n8\n4\n1\n7\n110\n202\n") }
      end

      context "with supers that hand on the block of the method or give another one" do
        let(:fixture) { "supers_that_hand_on_block_of_method_or_give_another_one" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("11\n102\n28\n-1\n") }
      end

      context "with supers that forward the block of the method with ..." do
        let(:source) { <<~RUBY }
          #{block_prelude}class A
            def m(n, by: 1) = block_given? ? yield(n + by) : -1
          end
          class B < A
            def m(...) = super(...)
          end
          class C < B
            def m(n, ...) = super(n + 10, ...)
          end
          v = 100
          show(B.new.m(1) { |x| x + 5 })
          show(B.new.m(2, by: 3) { |x| x + v })
          show(B.new.m(4))
          show(B.new.m(4, &nil))
          show(C.new.m(5, by: 2) { |x| x + 20 })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n105\n-1\n-1\n37\n") }
      end

      context "with blocks passed to receivers that may be nil" do
        let(:fixture) { "blocks_passed_to_receivers_that_may_be_nil" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n-1\n104\n108\n9\n") }
      end

      context "with blocks that create instances and arrays" do
        let(:fixture) { "blocks_that_create_instances_and_arrays" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n7\n3\n") }
      end

      context "with a block that calls a recursive method which returns the objects it creates" do
        let(:fixture) { "block_that_calls_recursive_method" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n2\n1\n2\n1\n1\n") }
      end

      context "with a block that uses an object that can move and expands a call on an instance of another class" do
        let(:fixture) { "block_that_uses_object_that_can_move" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n2\n6\n2\n") }
      end

      context "with a block whose loop keeps the objects it creates" do
        let(:fixture) { "block_whose_loop_keeps_objects_it_creates" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n3\n2\n3\n2\n1\n") }
      end

      context "with blocks that raise and rescue exceptions" do
        let(:fixture) { "blocks_that_raise_and_rescue_exceptions" }

        it { is_expected.to eq(expected_source) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("101\n105\n50\n58\n103\n") }
      end

      context "with a default value that always raises for a parameter of a block in a method" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Exception
          end
          class Boom < Exception
          end
          def go(&b)
            yield
            nil
          end
          def run
            go { |a = Primitive.raise_exception(Boom)| show(1) }
          rescue Boom
            show(2)
          end
          run
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n") }
      end
    end
  end
end

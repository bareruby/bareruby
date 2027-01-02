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
        Primitive.native_def :number, function: :number, returns: Float, parameters: { kind: Int }
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ArgumentError < StandardError
      end
      class IndexError < StandardError
      end
      class LocalJumpError < StandardError
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class RangeError < StandardError
      end
      class RuntimeError < StandardError
      end
      class TypeError < StandardError
      end
      class Boom < StandardError
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      #include <limits>
      float BareRuby::Object::number(int32_t kind) {
        return kind == 0 ? std::numeric_limits<float>::quiet_NaN() : static_cast<float>(kind);
      }
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
    CPP

    context "with operations on nil that raise a TypeError whose class undefines initialize" do
      let(:program_text) { <<~RUBY }
        class TypeError
          undef_method :initialize
        end
        def raised(value)
          Primitive.raise_exception(value)
        rescue TypeError
          1
        rescue NoMethodError
          2
        rescue Boom
          3
        end
        def added(value)
          4 + value
        rescue TypeError
          5
        rescue NoMethodError
          6
        end
        def read(index)
          [7][index] || 0
        rescue TypeError
          8
        rescue NoMethodError
          9
        end
        def stored(index)
          [0][index] = 10
        rescue TypeError
          11
        rescue NoMethodError
          12
        end
        c = true
        show(raised(c ? nil : Boom))
        show(raised(c ? Boom : nil))
        show(added(c ? nil : 0))
        show(added(c ? 0 : nil))
        show(read(c ? nil : 0))
        show(read(c ? 0 : nil))
        show(stored(c ? nil : 0))
        show(stored(c ? 0 : nil))
      RUBY

      it { is_expected.to eq("2\n3\n6\n4\n9\n7\n12\n10\n") }
    end

    context "with operations that raise a RuntimeError whose class undefines initialize" do
      let(:program_text) { <<~RUBY }
        class RuntimeError
          undef_method :initialize
        end
        class Base
          def put(value) = @@level = value
        end
        class Pin < Base
          def level = @@level
          def write(value) = @@level = value
        end
        def again = Primitive.raise_exception
        def alone
          again
        rescue RuntimeError
          1
        rescue NoMethodError
          2
        end
        def handled
          Primitive.raise_exception(Boom)
        rescue Boom
          again
        end
        def passed
          handled
        rescue RuntimeError
          3
        rescue Boom
          4
        end
        def read
          Pin.new.level
        rescue RuntimeError
          5
        rescue NoMethodError
          6
        end
        def written
          Pin.new.write(7)
        rescue RuntimeError
          8
        rescue NoMethodError
          9
        end
        show(alone)
        show(passed)
        show(written)
        show(read)
        Base.new.put(0)
        show(read)
        show(written)
      RUBY

      it { is_expected.to eq("2\n4\n7\n7\n6\n9\n") }
    end

    context "with operations that raise an ArgumentError whose class undefines initialize" do
      let(:program_text) { <<~RUBY }
        class ArgumentError
          undef_method :initialize
        end
        class Integer
          def half = 1
        end
        class NilClass
          def half(value) = value
        end
        def called(value)
          value.half
        rescue ArgumentError
          2
        rescue NoMethodError
          3
        end
        def bounded(first)
          range = first..1.5
          4
        rescue ArgumentError
          5
        rescue NoMethodError
          6
        end
        c = true
        show(called(c ? nil : 0))
        show(called(c ? 0 : nil))
        show(bounded(number(0)))
        show(bounded(number(1)))
      RUBY

      it { is_expected.to eq("3\n1\n6\n4\n") }
    end

    context "with assignments that raise an IndexError and a RangeError whose classes undefine initialize" do
      let(:program_text) { <<~RUBY }
        class IndexError
          undef_method :initialize
        end
        class RangeError
          undef_method :initialize
        end
        def stored(index)
          [0][index] = 1
        rescue IndexError
          2
        rescue RangeError
          3
        rescue NoMethodError
          4
        end
        show(stored(-2))
        show(stored(1))
        show(stored(0))
      RUBY

      it { is_expected.to eq("4\n4\n1\n") }
    end

    context "with an assignment after the last element when only IndexError undefines initialize" do
      let(:program_text) { <<~RUBY }
        class IndexError
          undef_method :initialize
        end
        def stored(index)
          [0][index] = 1
        rescue IndexError
          2
        rescue RangeError
          3
        rescue NoMethodError
          4
        end
        show(stored(-2))
        show(stored(1))
      RUBY

      it { is_expected.to eq("4\n3\n") }
    end

    context "with a yield and jumps that raise a LocalJumpError whose class undefines initialize" do
      let(:program_text) { <<~RUBY }
        class LocalJumpError
          undef_method :initialize
        end
        def yielded(&block)
          yield
        rescue LocalJumpError
          1
        rescue NoMethodError
          2
        end
        def keep(now, &block)
          $kept = block
          yield if now
        end
        def broken(now)
          keep(now) { break 3 }
        end
        def returned(now)
          keep(now) { return 4 }
          5
        end
        def ended
          block = $kept
          block.call if block
          6
        rescue LocalJumpError
          7
        rescue NoMethodError
          8
        end
        now = false
        block = now ? -> { 9 } : nil
        show(yielded(&block))
        broken(true)
        broken(false)
        show(ended)
        show(returned(true))
        show(returned(false))
        show(ended)
      RUBY

      it { is_expected.to eq("2\n8\n4\n5\n8\n") }
    end

    context "with operations that raise a NameError and a NoMethodError whose classes undefine initialize" do
      let(:program_text) { <<~RUBY }
        class NameError
          undef_method :initialize
        end
        class Integer
          def half = 1
        end
        def read
          LIMIT
        rescue NoMethodError
          2
        rescue NameError
          3
        end
        def called(value)
          value.half
        rescue NoMethodError
          4
        end
        show(read)
        show(called(true ? nil : 0))
        LIMIT = 5
        show(read)
      RUBY

      it { is_expected.to eq("3\n4\n5\n") }
    end

    context "with a failure in a method with an ensure clause when StandardError undefines initialize" do
      let(:program_text) { <<~RUBY }
        class StandardError
          undef_method :initialize
        end
        def added(value)
          1 + value
        ensure
          show(2)
        end
        def rescued(value)
          added(value)
        rescue TypeError
          3
        rescue => e
          4
        end
        show(rescued(true ? nil : 0))
      RUBY

      it { is_expected.to eq("2\n4\n") }
    end

    context "with a failure whose class defines initialize again after its superclass undefines it" do
      let(:program_text) { <<~RUBY }
        class StandardError
          undef_method :initialize
        end
        class TypeError
          def initialize(message = nil) = nil
        end
        def added(value)
          1 + value
        rescue TypeError
          2
        rescue NoMethodError
          3
        end
        show(added(true ? nil : 0))
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a call that no method accepts in the clause that takes the exception of a failure" do
      let(:program_text) { <<~RUBY }
        class TypeError
          undef_method :initialize
        end
        def added(value)
          1 + value
        rescue TypeError
          2
        rescue NoMethodError => e
          e.half
        end
        show(added(true ? nil : 0))
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:53: no definition of 'half' accepts this call") }
    end

    context "with a call that no method accepts in a clause that no exception of a failure reaches" do
      let(:program_text) { <<~RUBY }
        class TypeError
          undef_method :initialize
        end
        def added(value)
          1 + value
        rescue TypeError => e
          e.half
        rescue NoMethodError
          2
        end
        show(added(true ? nil : 0))
      RUBY

      it { is_expected.to eq("2\n") }
    end
  end
end

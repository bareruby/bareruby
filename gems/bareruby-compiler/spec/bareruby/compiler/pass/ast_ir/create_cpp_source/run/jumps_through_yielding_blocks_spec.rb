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
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      def closing(number)
        yield number
      ensure
        show(number + 100)
      end
      def pass(number) = yield(number)
      def keep(&block) = block
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a block that yields to a block that returns" do
      let(:program_text) { <<~RUBY }
        def around(number) = closing(number) { |value| yield value }
        def leave(number)
          around(number) { |value| return 5 if value < 2 }
          6
        end
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that yields to a block that breaks" do
      let(:program_text) { <<~RUBY }
        def around(number) = closing(number) { |value| yield value }
        show(around(1) { |value| break 5 if value < 2; 6 })
        show(around(3) { |value| break 5 if value < 2; 6 })
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that yields to a block that breaks in a method defined after the call" do
      let(:program_text) { <<~RUBY }
        def leave(number) = around(number) { |value| break 5 if value < 2; 6 }
        def around(number) = closing(number) { |value| yield value }
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that calls the Proc of a block that breaks" do
      let(:program_text) { <<~RUBY }
        def around(number, &block) = closing(number) { |value| block.call(value) }
        show(around(1) { |value| break 5 if value < 2; 6 })
      RUBY

      it { is_expected.to eq("101\n5\n") }
    end

    context "with a block that calls a stored Proc that returns" do
      let(:program_text) { <<~RUBY }
        def around(number, stored) = closing(number) { |value| stored.call(value) }
        def leave(number)
          around(number, keep { |value| return 5 if value < 2; 7 })
          6
        end
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that calls a method that calls a stored Proc that returns" do
      let(:program_text) { <<~RUBY }
        def run(value) = $stored.call(value)
        def around(number) = closing(number) { |value| run(value) }
        def leave(number)
          $stored = keep { |value| return 5 if value < 2; 7 }
          around(number)
          6
        end
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that passes on a block that breaks with &" do
      let(:program_text) { <<~RUBY }
        def around(number, &block) = closing(number) { |value| pass(value, &block) }
        show(around(1) { |value| break 5 if value < 2; 6 })
      RUBY

      it { is_expected.to eq("101\n5\n") }
    end

    context "with a method that forwards a block that returns to a method whose block yields to it" do
      let(:program_text) { <<~RUBY }
        def around(number) = closing(number) { |value| yield value }
        def forward(...) = around(...)
        def leave(number)
          forward(number) { |value| return 5 if value < 2; 7 }
          6
        end
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with a block that calls super with a block that yields to a block that breaks" do
      let(:program_text) { <<~RUBY }
        class Base
          def around(number) = yield(number)
        end
        class Derived < Base
          def around(number) = closing(number) { |value| super(value) { |other| yield other } }
        end
        show(Derived.new.around(1) { |value| break 5 if value < 2; 6 })
        show(Derived.new.around(3) { |value| break 5 if value < 2; 6 })
      RUBY

      it { is_expected.to eq("101\n5\n103\n6\n") }
    end

    context "with blocks that yield through two methods to a block that returns" do
      let(:program_text) { <<~RUBY }
        def inner(number) = closing(number + 10) { yield number }
        def outer(number) = closing(number) { |value| inner(value) { |other| yield other } }
        def leave(number)
          outer(number) { |value| return 5 if value < 2 }
          6
        end
        show(leave(1))
        show(leave(3))
      RUBY

      it { is_expected.to eq("111\n101\n5\n113\n103\n6\n") }
    end

    context "with a block that yields to a block that breaks through an ensure clause in an ensure clause" do
      let(:program_text) { <<~RUBY }
        def closing_twice(number)
          show(number)
        ensure
          begin
            begin
              yield number
            ensure
              show(number + 300)
            end
          ensure
            show(number + 400)
          end
        end
        def around(number) = closing_twice(number) { |value| yield value }
        show(around(1) { |value| break 5 if value < 2; 6 })
      RUBY

      it { is_expected.to eq("1\n301\n401\n5\n") }
    end

    context "with a block that yields to a block that returns from a loop" do
      let(:program_text) { <<~RUBY }
        def around(number) = closing(number) { |value| yield value }
        def leave
          number = 1
          while number < 5
            around(number) { |value| return 7 if 2 < value }
            number = number + 1
          end
          8
        end
        show(leave)
      RUBY

      it { is_expected.to eq("101\n102\n103\n7\n") }
    end

    context "with a block that yields and calls the same method again with a block that breaks" do
      let(:program_text) { <<~RUBY }
        def count(number)
          closing(number) do |value|
            yield value
            count(value + -1) { |other| break if other < 1; show(other) } if 0 < value
          end
        end
        count(2) { |value| show(value) }
      RUBY

      it { is_expected.to eq("2\n1\n100\n101\n102\n") }
    end
  end
end

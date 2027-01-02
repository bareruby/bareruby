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
      class Symbol
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class NoMethodError < Exception
      end
      class Boom < Exception
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        def twice = self + self
      end
      class NilClass
        def pass(number, &block) = block ? block.call(number) : number
        def number(value) = value
      end
      class Box
      end
      def box(number) = number < 1 ? nil : Box.new
      def boom = Primitive.raise_exception(Boom)
      def seen(number)
        show(number)
        number
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with safe navigation to a method that the class does not have" do
      let(:program_text) { <<~RUBY }
        def run(box, block)
          box&.pass(seen(1), &(show(2); block))
          show(3)
        rescue NoMethodError
          show(4)
        end
        run(box(1), ->(number) { number })
        run(box(0), ->(number) { number })
      RUBY

      it { is_expected.to eq("1\n2\n4\n3\n") }
    end

    context "with safe navigation whose value the program reads" do
      let(:program_text) { <<~RUBY }
        def run(box, block)
          value = box&.pass(1, &block)
          show(value ? 2 : 3)
        rescue NoMethodError
          show(4)
        end
        run(box(1), ->(number) { number })
        run(box(0), ->(number) { number })
      RUBY

      it { is_expected.to eq("4\n3\n") }
    end

    context "with a method that only NilClass has" do
      let(:program_text) { <<~RUBY }
        def run(box, block)
          show(box.pass(seen(1), &(show(2); block)))
        rescue NoMethodError
          show(4)
        end
        run(box(1), ->(number) { number + 7 })
        run(box(0), ->(number) { number + 7 })
      RUBY

      it { is_expected.to eq("1\n2\n4\n1\n2\n8\n") }
    end

    context "with a method of NilClass that takes no block" do
      let(:program_text) { <<~RUBY }
        def run(box, block)
          show(box.number(seen(1), &(show(2); block)))
        rescue NoMethodError
          show(4)
        end
        run(box(1), ->(number) { number })
        run(box(0), ->(number) { number })
      RUBY

      it { is_expected.to eq("1\n2\n4\n1\n2\n1\n") }
    end

    context "with a symbol" do
      let(:program_text) { <<~RUBY }
        def run(box)
          show(box.pass(3, &:twice))
        rescue NoMethodError
          show(4)
        end
        run(box(1))
        run(box(0))
      RUBY

      it { is_expected.to eq("4\n6\n") }
    end

    context "with nil" do
      let(:program_text) { <<~RUBY }
        def run(box)
          show(box.pass(3, &nil))
        rescue NoMethodError
          show(4)
        end
        run(box(1))
        run(box(0))
      RUBY

      it { is_expected.to eq("4\n3\n") }
    end

    context "with the block of the method around the call" do
      let(:program_text) { <<~RUBY }
        def run(box, &)
          show(box.pass(3, &))
        rescue NoMethodError
          show(4)
        end
        run(box(1)) { |number| number + 5 }
        run(box(0)) { |number| number + 5 }
        run(box(0))
      RUBY

      it { is_expected.to eq("4\n8\n3\n") }
    end

    context "with a block argument that always raises" do
      let(:program_text) { <<~RUBY }
        def run(box)
          box&.pass(seen(1), &(show(2); boom))
          show(3)
        rescue NoMethodError
          show(4)
        rescue Boom
          show(5)
        end
        run(box(1))
        run(box(0))
      RUBY

      it { is_expected.to eq("1\n2\n5\n3\n") }
    end

    context "with a block argument that assigns the variable of the receiver" do
      let(:program_text) { <<~RUBY }
        def run(box, block)
          show(box.pass(1, &(box = nil; block)))
        rescue NoMethodError
          show(4)
        end
        run(box(1), ->(number) { number + 7 })
        run(box(0), ->(number) { number + 7 })
      RUBY

      it { is_expected.to eq("4\n8\n") }
    end

    context "with an ensure clause around calls in a loop" do
      let(:program_text) { <<~RUBY }
        def run(block)
          number = 0
          while number < 2
            begin
              show(box(number).pass(number, &block))
            ensure
              show(9)
            end
            number = number + 1
          end
        end
        begin
          run(->(number) { number + 7 })
        rescue NoMethodError
          show(4)
        end
      RUBY

      it { is_expected.to eq("7\n9\n9\n4\n") }
    end
  end
end

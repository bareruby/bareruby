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
      end
      class Object < BasicObject
        include Kernel
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Array
        def [](index) = Primitive.array_element(index)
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
      end
      class NilClass
        def nil? = true
        def both(number) = number
        def ==(other) = other < 0
      end
      class Box
        attr_accessor :kept
        def add(number, &block) = block ? number + block.call : number
        def both(number) = yield + number
        def ==(other) = other < 1
      end
      def boom = Primitive.raise_exception(Boom)
      def seen(number)
        show(number)
        number
      end
      def maybe_box(number) = number < 1 ? nil : Box.new
      def kept_box(number, kept:) = kept < number ? nil : Box.new
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with safe navigation to a method that the class has" do
      let(:program_text) { <<~RUBY }
        def run(block)
          show(maybe_box(boom)&.add(seen(2), &(show(3); block)))
        rescue Boom
          show(4)
        end
        run(-> { 5 })
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with safe navigation to a method that the class does not have" do
      let(:program_text) { <<~RUBY }
        def run = maybe_box(boom)&.missing(2)
        begin
          run
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a method that NilClass and the class have" do
      let(:program_text) { <<~RUBY }
        def run
          show(maybe_box(boom).both(seen(2)) { 3 })
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with an operator" do
      let(:program_text) { <<~RUBY }
        def run
          maybe_box(boom) == seen(2)
          show(3)
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a condition that asks whether the receiver is nil" do
      let(:program_text) { <<~RUBY }
        def run
          show(maybe_box(boom).nil? ? 2 : 3)
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with an element of an array whose first element raises" do
      let(:program_text) { <<~RUBY }
        def run
          show([boom, 1][0].nil? ? 2 : 3)
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with a keyword argument that raises" do
      let(:program_text) { <<~RUBY }
        def run
          show(kept_box(seen(1), kept: boom)&.add(seen(2)))
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with an assignment to an attribute" do
      let(:program_text) { <<~RUBY }
        def run
          maybe_box(boom)&.kept = seen(2)
          show(3)
        rescue Boom
          show(4)
        end
        run
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with an argument of the receiver that returns or raises" do
      let(:program_text) { <<~RUBY }
        def run(number)
          maybe_box(number < 1 ? (return 5) : boom)&.add(seen(2))
          3
        end
        begin
          show(run(0))
          show(run(1))
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("5\n4\n") }
    end

    context "with an ensure clause around a call in a loop" do
      let(:program_text) { <<~RUBY }
        def run(number)
          while number < 3
            begin
              number = number + 1
              maybe_box(number < 2 ? (next) : boom)&.add(seen(2))
            ensure
              show(9)
            end
          end
        end
        begin
          run(0)
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("9\n9\n4\n") }
    end
  end
end

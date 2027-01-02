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
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        def raise(...) = Primitive.raise_exception(...)
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Array
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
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
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Failure < StandardError
      end
      class Box
        attr_reader :value
        def initialize(value) = @value = value
      end
      def run(&b) = yield
      def pass(n, &b) = yield(n)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a yield in a method that takes nil in the place of a lambda" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : -> { 9 }
        begin
          run(&b)
        rescue LocalJumpError
          show("no block")
        end
      RUBY

      it { is_expected.to eq("no block\n") }
    end

    context "with a call of a lambda under a condition that is never true" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : -> { 9 }
        b.call if b
        show("end")
      RUBY

      it { is_expected.to eq("end\n") }
    end

    context "with safe navigation calls of a lambda and a proc that are always nil" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : ->(x) { x + 1 }
        c = true ? nil : proc { "text" }
        show(b&.call(show(1)))
        show(c&.call)
      RUBY

      it { is_expected.to eq("nil\nnil\n") }
    end

    context "with a call on nil in the place of a lambda" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : ->(x) { x }
        begin
          show(b.call((show(1); 2)))
        rescue NoMethodError
          show("no method")
        end
      RUBY

      it { is_expected.to eq("1\nno method\n") }
    end

    context "with block_given? and the block variable around calls of a block that is always nil" do
      let(:program_text) { <<~RUBY }
        def choose(&b)
          show(block_given? ? yield : 1)
          show(b ? b.call : 2)
          show(b&.call)
          yield if b
          3
        end
        b = true ? nil : -> { 9 }
        show(choose(&b))
      RUBY

      it { is_expected.to eq("1\n2\nnil\n3\n") }
    end

    context "with arguments of a yield that finds no block" do
      let(:program_text) { <<~RUBY }
        def pass_shown(&b) = yield((show(1); 3), k: (show(2); 4))
        b = true ? nil : ->(x, k:) { x + k }
        begin
          show(pass_shown(&b))
        rescue LocalJumpError
          show("no block")
        end
      RUBY

      it { is_expected.to eq("1\n2\nno block\n") }
    end

    context "with an array as the argument of a yield that finds no block" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : proc { |x, y| x + y }
        begin
          show(pass([1, 2], &b))
        rescue LocalJumpError
          show("no block")
        end
      RUBY

      it { is_expected.to eq("no block\n") }
    end

    context "with a string, an instance and nil as the values of blocks that never run" do
      let(:program_text) { <<~RUBY }
        text = true ? nil : -> { "text" }
        box = true ? nil : -> { Box.new(4) }
        empty = true ? nil : -> { nil }
        begin
          show(run(&text))
        rescue LocalJumpError
          show("no string")
        end
        begin
          show(run(&box).value)
        rescue LocalJumpError
          show("no instance")
        end
        show(box.call.value) if box
        show(text&.call)
        begin
          show(run(&empty))
        rescue LocalJumpError
          show("no nil")
        end
      RUBY

      it { is_expected.to eq("no string\nno instance\nnil\nno nil\n") }
    end

    context "with a lambda that always raises and never runs" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : -> { raise(Failure) }
        begin
          run(&b)
        rescue LocalJumpError
          show("no block")
        end
        b.call if b
        show("end")
      RUBY

      it { is_expected.to eq("no block\nend\n") }
    end

    context "with nil from an instance variable and a global variable" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(b) = @b = b
          def visit
            @b.call if @b
            show(@b&.call)
            run(&@b)
          end
        end
        $b = true ? nil : -> { 9 }
        begin
          Holder.new(true ? nil : -> { 9 }).visit
        rescue LocalJumpError
          show("no block")
        end
        begin
          $b.call if $b
          run(&$b)
        rescue LocalJumpError
          show("no global block")
        end
      RUBY

      it { is_expected.to eq("nil\nno block\nno global block\n") }
    end

    context "with a yield and calls in begin and ensure" do
      let(:program_text) { <<~RUBY }
        def guard(&b)
          begin
            yield
          ensure
            show(b&.call)
            show(1)
          end
        rescue LocalJumpError
          show("inside")
          7
        ensure
          show("after")
        end
        b = true ? nil : -> { 9 }
        show(guard(&b))
      RUBY

      it { is_expected.to eq("nil\n1\ninside\nafter\n7\n") }
    end

    context "with a yield in the block of another method" do
      let(:program_text) { <<~RUBY }
        def outer(&b) = pass(1) { |x| yield(x) }
        b = true ? nil : ->(x) { x }
        begin
          show(outer(&b))
        rescue LocalJumpError
          show("no block")
        end
      RUBY

      it { is_expected.to eq("no block\n") }
    end

    context "with a loop that keeps the instances of a block that never runs" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : ->(x) { Box.new(x) }
        box = nil
        i = 0
        while i < 2
          i = i + 1
          last = box
          box = b.call(i) if b
          begin
            box = pass(i, &b)
          rescue LocalJumpError
            show(i)
          end
          show(last ? last.value : 0)
        end
      RUBY

      it { is_expected.to eq("1\n0\n2\n0\n") }
    end

    context "with a method that takes nil in one call and a block in another" do
      let(:program_text) { <<~RUBY }
        b = true ? nil : -> { 9 }
        begin
          show(run(&b))
        rescue LocalJumpError
          show("no block")
        end
        show(run { 3 })
      RUBY

      it { is_expected.to eq("no block\n3\n") }
    end
  end
end

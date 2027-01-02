# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    # A read of an object that has ended often gives the right output, so the program checks its own memory.
    subject(:output) { program_output({ **files, "native.cpp" => native_text }, "-fsanitize=address") }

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
        Primitive.native_def :show_text, function: :show_text, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class Bool
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Label
        attr_accessor :text
        def initialize(text) = @text = text
      end
      class Upper
        def pick(n) = yield(n)
        def self.pick(n) = yield(n)
      end
      class Lower < Upper
        def pick(n) = super
        def self.pick(n) = super
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String text;
        text = {digits + value, 1};
        return &text;
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an object that return in the block gives" do
      let(:program_text) { <<~RUBY }
        def make(n)
          Lower.new.pick(n) { |x| return Label.new("l\#{x}") }
        end
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("l1\n") }
    end

    context "with an object that break in the block of a class method gives" do
      let(:program_text) { <<~RUBY }
        def make(n) = Lower.pick(n) { |x| break Label.new("l\#{x}") }
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("l1\n") }
    end

    context "with a string that is the last value of the block" do
      let(:program_text) { <<~RUBY }
        def make(n) = Lower.pick(n) { |x| "t\#{x}" }
        first = make(1)
        second = make(2)
        show_text("\#{first}\#{second}")
      RUBY

      it { is_expected.to eq("t1t2\n") }
    end

    context "with an argument of super that the block stores in a variable around it" do
      let(:program_text) { <<~RUBY }
        class Upper
          def give(label) = yield(label)
        end
        class Lower
          def give(n) = super(Label.new("l\#{n}"))
        end
        def show_given(n)
          kept = Label.new("none")
          Lower.new.give(n) { |label| kept = label; nil }
          show_text(kept.text)
        end
        show_given(3)
      RUBY

      it { is_expected.to eq("l3\n") }
    end

    context "with a loop that gives the block an object and keeps the one before it" do
      let(:program_text) { <<~RUBY }
        class Upper
          def each_label(n)
            i = 0
            last = nil
            while i < n
              i = i + 1
              last = yield(Label.new("l\#{i}"))
            end
            last
          end
        end
        class Lower
          def each_label(n) = super
        end
        def show_labels(n)
          kept = Label.new("none")
          before = Lower.new.each_label(n) { |label| earlier = kept; kept = label; earlier }
          show_text(before.text)
          show_text(kept.text)
        end
        show_labels(4)
      RUBY

      it { is_expected.to eq("l3\nl4\n") }
    end

    context "with a block that the method of the superclass keeps" do
      let(:program_text) { <<~RUBY }
        class Upper
          def keep(&block)
            @block = block
            nil
          end
          def run = @block.call
        end
        class Lower
          def keep = super
        end
        def store(lower, n)
          label = Label.new("k\#{n}")
          lower.keep { label.text }
        end
        lower = Lower.new
        store(lower, 7)
        show_text(lower.run)
      RUBY

      it { is_expected.to eq("k7\n") }
    end

    context "with a block that initialize of the superclass keeps" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(&block) = @block = block
          def run = @block.call
        end
        class SmallHolder < Holder
          def initialize = super
        end
        def hold(n)
          label = Label.new("k\#{n}")
          SmallHolder.new { label.text }
        end
        holder = hold(7)
        show_text(holder.run)
      RUBY

      it { is_expected.to eq("k7\n") }
    end

    context "with two supers one after another" do
      let(:program_text) { <<~RUBY }
        class Lowest < Lower
          def pick(n) = super(n)
        end
        def make(n)
          Lowest.new.pick(n) { |x| return Label.new("l\#{x}") }
        end
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("l1\n") }
    end

    context "with a super that calls the method of a module" do
      let(:program_text) { <<~RUBY }
        module Picks
          def pick(n) = yield(n)
        end
        class Picker
          include Picks
          def pick(n) = super
        end
        def make(n)
          Picker.new.pick(n) { |x| return Label.new("l\#{x}") }
        end
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("l1\n") }
    end

    context "with a method that assigns the variable of its block before super" do
      let(:program_text) { <<~RUBY }
        class Lower
          def pick(n, &block)
            block = proc { |x| x + 1 }
            show(block.call(n))
            super
          end
        end
        def make(n)
          Lower.new.pick(n) { |x| return Label.new("l\#{x}") }
        end
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("2\nl1\n") }
    end

    context "with a block that super takes as its argument" do
      let(:program_text) { <<~RUBY }
        class Lower
          def pick(n, &block) = super(n, &block)
        end
        def make(n)
          Lower.new.pick(n) { |x| return Label.new("l\#{x}") }
        end
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("l1\n") }
    end

    context "with a super that has its own block" do
      let(:program_text) { <<~RUBY }
        class Lower
          def pick(n) = super(n) { |x| Label.new("o\#{x}") }
        end
        def make(n) = Lower.new.pick(n) { |x| Label.new("l\#{x}") }
        label = make(1)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("o1\n") }
    end
  end
end

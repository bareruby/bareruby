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
        def raise(...) = Primitive.raise_exception(...)
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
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
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
      end
      class String
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Box
        attr_accessor :item, :block
        def initialize(item, &block)
          @item = item
          @block = block
        end
        def run
          block = @block
          block ? block.call : 50
        end
        def each
          yield @item
          yield @item + 1
        end
      end
      def give(number) = yield(number)
      def ignore = 40
      def maybe(&block) = block ? block.call : 60
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
    CPP

    context "with a method that calls its block" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(maybe(&(show(1); show(2); five)))
      RUBY

      it { is_expected.to eq("1\n2\n5\n") }
    end

    context "with statements between begin and end" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(maybe(&begin; show(1); five; end))
      RUBY

      it { is_expected.to eq("1\n5\n") }
    end

    context "with a method that yields" do
      let(:program_text) { <<~RUBY }
        add = ->(number) { number + 1 }
        show(give((show(1); 2), &(show(3); add)))
      RUBY

      it { is_expected.to eq("1\n3\n3\n") }
    end

    context "with a method that takes no block" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(ignore(&(show(1); five)))
      RUBY

      it { is_expected.to eq("1\n40\n") }
    end

    context "with new" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(Box.new(1, &(show(2); five)).run)
      RUBY

      it { is_expected.to eq("2\n5\n") }
    end

    context "with super" do
      let(:program_text) { <<~RUBY }
        class Wide < Box
          def initialize(item, &block)
            super(item + 1, &(show(item); block))
          end
        end
        wide = Wide.new(1) { 5 }
        show(wide.item)
        show(wide.run)
      RUBY

      it { is_expected.to eq("1\n2\n5\n") }
    end

    context "with calls with safe navigation" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number)
        pick(5)&.each(&(show(1); ->(number) { show(number) }))
        pick(1)&.each(&(show(2); ->(number) { show(number) }))
      RUBY

      it { is_expected.to eq("1\n5\n6\n") }
    end

    context "with a call of a lambda" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        add = ->(number, &block) { block ? block.call + number : number }
        show(add.call(2, &(show(1); five)))
      RUBY

      it { is_expected.to eq("1\n7\n") }
    end

    context "with proc" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(proc(&(show(1); five)).call)
      RUBY

      it { is_expected.to eq("1\n5\n") }
    end

    context "with a block that a method forwards" do
      let(:program_text) { <<~RUBY }
        def forward(...) = give(...)
        add = ->(number) { number + 1 }
        show(forward(2, &(show(1); add)))
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a lambda that reads a variable that the statements assign" do
      let(:program_text) { <<~RUBY }
        show(maybe(&(number = 3; -> { number + 1 })))
      RUBY

      it { is_expected.to eq("4\n") }
    end

    context "with statements that assign to the variables of the receiver and the argument" do
      let(:program_text) { <<~RUBY }
        class Box
          def add(number) = yield(@item + number)
        end
        box = Box.new(1)
        number = 2
        show(box.add(number, &(box = Box.new(10); number = 20; ->(sum) { sum })))
        show(box.item + number)
      RUBY

      it { is_expected.to eq("3\n30\n") }
    end

    context "with nil after the other statements" do
      let(:program_text) { <<~RUBY }
        five = -> { 5 }
        show(maybe(&(show(1); nil)))
        show(maybe(&(five = nil; five)))
      RUBY

      it { is_expected.to eq("1\n60\n60\n") }
    end

    context "with a block argument in an expanded block" do
      let(:program_text) { <<~RUBY }
        def twice
          yield 1
          yield 2
        end
        twice { |number| show(maybe(&(show(number); -> { number + 5 }))) }
      RUBY

      it { is_expected.to eq("1\n6\n2\n7\n") }
    end

    context "with a return before the last statement" do
      let(:program_text) { <<~RUBY }
        def pass(number, &block) = maybe(&(return 9 if number < 2; block))
        show(pass(1) { 5 })
        show(pass(3) { 5 })
      RUBY

      it { is_expected.to eq("9\n5\n") }
    end

    context "with a break and a next before the last statement" do
      let(:program_text) { <<~RUBY }
        number = 0
        while number < 9
          number = number + 1
          maybe(&(next if number < 3; break if 4 < number; -> { show(number) }))
        end
        show(number)
      RUBY

      it { is_expected.to eq("3\n4\n5\n") }
    end

    context "with a raise before the last statement" do
      let(:program_text) { <<~RUBY }
        def pass(number, &block)
          maybe(&(raise(StandardError) if number < 2; block))
        rescue StandardError
          9
        end
        show(pass(1) { 5 })
        show(pass(3) { 5 })
      RUBY

      it { is_expected.to eq("9\n5\n") }
    end

    context "with a block that breaks and a block that returns from the method around it" do
      let(:program_text) { <<~RUBY }
        def pass(&block)
          maybe(&(show(1); block))
          show(2)
        end
        def leave
          pass { return 6 }
          7
        end
        show(pass { break 5 })
        show(leave)
      RUBY

      it { is_expected.to eq("1\n5\n1\n6\n") }
    end

    context "with new objects that a loop keeps" do
      let(:program_text) { <<~RUBY }
        number = 0
        kept = Box.new(0)
        while number < 3
          number = number + 1
          kept = Box.new(number, &(inner = Box.new(number + 5); older = kept; -> { inner.item + older.item }))
          show(kept.run)
        end
        show(kept.run)
      RUBY

      it { is_expected.to eq("6\n8\n10\n10\n") }
    end

    context "with new strings that a loop keeps" do
      let(:program_text) { <<~RUBY }
        class Label
          attr_accessor :text
        end
        label = Label.new
        number = 0
        while number < 3
          number = number + 1
          maybe(&(label.text = "m\#{number}" if number < 3; -> { show(label.text || "nil"); 0 }))
        end
        show(label.text || "nil")
      RUBY

      it { is_expected.to eq("m1\nm2\nm2\nm2\n") }
    end

    context "with empty parentheses and an empty begin" do
      let(:program_text) { <<~RUBY }
        show(maybe(&()))
        show(maybe(&begin; end))
        show(ignore(&()))
        show(Box.new(1, &()).run)
      RUBY

      it { is_expected.to eq("60\n60\n40\n50\n") }
    end

    context "with empty parentheses passed to proc" do
      let(:core_text) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
      RUBY
      let(:program_text) { "proc(&())\n" }

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: tried to create Proc object without a block") }
    end
  end
end

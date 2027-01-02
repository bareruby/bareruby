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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
      end
      class Array
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Label
        attr_accessor :text
        def initialize(text) = @text = text
      end
      def fill(n)
        first = Label.new("one \#{n}")
        second = Label.new("two \#{n}")
        first.text = second.text
        n
      end
      def close(n, &block)
        block.call(n)
        Label.new("body \#{n}")
      ensure
        return Label.new("close \#{n}")
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      extern "C" const char* __asan_default_options() { return "detect_stack_use_after_return=1"; }
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with an ensure clause that reads the value of the return" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          label = Label.new("text #{n}")
          return label
        ensure
          fill(n)
          show(label.text)
          return Label.new("run #{n}")
        end
        label = run(1)
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("text 1\nrun 1\n") }
    end

    context "with an ensure clause that calls a method after a break from a block" do
      let(:program_text) { <<~'RUBY' }
        def run(n) = close(n) { |x| break Label.new("text #{x}") }
        label = run(1)
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("close 1\n") }
    end

    context "with a loop that runs the return of each round" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          last = Label.new("none")
          while true
            begin
              label = Label.new("text #{n}")
              return label
            ensure
              fill(n)
              show(last.text)
              last = label
              break if n == 2
              n = 2
              next
            end
          end
          last
        end
        label = run(1)
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\ntext 1\ntext 2\n") }
    end

    context "with a clause that ends the return only for one argument" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          return Label.new("text #{n}")
        ensure
          return Label.new("run #{n}") if n == 2
        end
        first = run(1)
        second = run(2)
        fill(2)
        show(first.text)
        show(second.text)
      RUBY

      it { is_expected.to eq("text 1\nrun 2\n") }
    end

    context "with a block that a call runs outside the clause too" do
      let(:program_text) { <<~'RUBY' }
        def twice(n, &block)
          show(close(n, &block).text)
          block.call(n)
        end
        def run(n) = twice(n) { |x| break Label.new("text #{x}") }
        label = run(1)
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("close 1\ntext 1\n") }
    end

    context "with a method that calls itself" do
      let(:program_text) { <<~'RUBY' }
        def run(n, text)
          return run(2, "next #{text}") if n == 1
          return Label.new(text)
        ensure
          fill(n)
          show(text)
          return Label.new("run #{text}")
        end
        label = run(1, "text")
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("next text\ntext\nrun text\n") }
    end

    context "with a break from a lambda whose call the clause is around" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          look = lambda { |x| break Label.new("text #{x}") }
          label = look.call(n)
          fill(n)
          show(label.text)
          Label.new("body #{n}")
        ensure
          return Label.new("run #{n}")
        end
        label = run(1)
        fill(2)
        show(label.text)
      RUBY

      it { is_expected.to eq("text 1\nrun 1\n") }
    end
  end
end

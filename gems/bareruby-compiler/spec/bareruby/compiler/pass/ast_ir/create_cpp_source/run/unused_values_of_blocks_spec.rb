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
      class Reader
        attr_reader :name
        def initialize(n)
          @name = "name \#{n}"
          yield n
        end
      end
      def pass(n, &block) = block.call(n)
      def keep(n, &block)
        pass(n, &block)
        "kept"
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

    context "with a block that gives a string to a method that does not use it" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) { |x| break "break #{x}" if x == 3; "text #{x}" }
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("kept\nbreak 3\n") }
    end

    context "with a block that gives an object with a string" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) { |x| return "return #{x}" if x == 3; Label.new("text #{x}") }
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("kept\nreturn 3\n") }
    end

    context "with a block that gives an array of strings" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) { |x| return "return #{x}" if x == 3; ["text #{x}"] }
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("kept\nreturn 3\n") }
    end

    context "with a next that gives a string" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) do |x|
            return "return #{x}" if x == 3
            next "next #{x}" if x == 1
            "text #{x}"
          end
        end
        show(run(1))
        show(run(2))
        show(run(3))
      RUBY

      it { is_expected.to eq("kept\nkept\nreturn 3\n") }
    end

    context "with a next that an ensure clause replaces with a break" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) do |x|
            next "next #{x}" if x == 1
            "text #{x}"
          ensure
            break "break #{x}"
          end
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("break 1\nbreak 2\n") }
    end

    context "with a block whose value is the string of a block inside it" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          keep(n) do |x|
            pass(x) { |y| return "return #{y}" if y == 3; "text #{y}" }
          end
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("kept\nreturn 3\n") }
    end

    context "with a yield that moves only the string of an object of its own method" do
      let(:program_text) { <<~'RUBY' }
        def hold(n)
          label = Label.new("label")
          yield label, n
        end
        def run(n)
          fill = proc do |label, x|
            label.text = "label #{x}"
            show(label.text)
            x == 2 ? "two #{x}" : "text #{x}"
          end
          hold(n, &fill)
          nil
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("label 1\nlabel 2\n") }
    end

    context "with a block of initialize" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          reader = Reader.new(n) { |x| return "return #{x}" if x == 3; "text #{x}" }
          reader.name
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("name 1\nreturn 3\n") }
    end

    context "with a break that gives a string from a lambda" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          name = "name #{n}"
          look = lambda { |x| break "break #{x}" if x == 1; "text #{x}" }
          look.call(n)
          "#{name} #{n}"
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("name 1 1\nname 2 2\n") }
    end

    context "with a block whose value takes the string of an object that a variable outside it keeps" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          label = Label.new("label")
          keep(n) do |x|
            return "return #{x}" if x == 3
            label = Label.new("text #{x}")
            Label.new(label.text)
          end
          label.text
        end
        show(run(1))
        show(run(3))
      RUBY

      it { is_expected.to eq("text 1\nreturn 3\n") }
    end
  end
end

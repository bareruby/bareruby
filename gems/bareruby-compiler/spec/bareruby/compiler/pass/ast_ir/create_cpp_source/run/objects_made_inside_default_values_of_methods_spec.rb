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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show_text, function: :show_text, returns: nil, parameters: { text: String }
        def raise(...) = Primitive.raise_exception(...)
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
      class Exception
      end
      class StandardError < Exception
      end
      class Boom < StandardError
      end
      class Failed < StandardError
        attr_reader :number, :text
        def initialize(number)
          @number = number
          @text = "f\#{number}"
        end
      end
      class Label
        attr_accessor :text
        def initialize(text) = @text = text
      end
      def held(number, &block) = block.call(number)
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

    context "with a block that raises and rescues" do
      let(:program_text) { <<~RUBY }
        def show_block(number = proc { |x| begin; Primitive.raise_exception(Boom); rescue Boom => e; x; end }.call(3)) = show(number)
        show_block
        show_block(8)
      RUBY

      it { is_expected.to eq("3\n8\n") }
    end

    context "with a lambda that reads the exception that it rescues" do
      let(:program_text) { <<~RUBY }
        def show_lambda(n, text = ->(x) { begin; raise Failed.new(x); rescue Failed => e; "\#{e.text}!"; end }.call(n)) = show_text(text)
        show_lambda(1)
        show_lambda(2, "given")
      RUBY

      it { is_expected.to eq("f1!\ngiven\n") }
    end

    context "with a block of a method that raises out of the call" do
      let(:program_text) { <<~RUBY }
        def show_held(n, label = begin
          held(n) { |x| raise Failed.new(x) if 1 < x; Label.new("l\#{x}") }
        rescue Failed => e
          Label.new("r\#{e.number}")
        end)
          show_text(label.text)
        end
        show_held(1)
        show_held(2)
      RUBY

      it { is_expected.to eq("l1\nr2\n") }
    end

    context "with a while loop whose last object the body reads" do
      let(:program_text) { <<~RUBY }
        def show_last(n, label = (i = 0; l = Label.new("a\#{n}"); while i < 3; i = i + 1; l = Label.new("w\#{i}"); end; l))
          show_text(label.text)
        end
        show_last(1)
        show_last(1, Label.new("given"))
      RUBY

      it { is_expected.to eq("w3\ngiven\n") }
    end

    context "with an until loop for a keyword of a class method" do
      let(:program_text) { <<~RUBY }
        class Host
          def self.make(n, label: (i = n; l = nil; until 4 < i; i = i + 1; l = Label.new("u\#{i}"); end; l)) = label
        end
        first = Host.make(1)
        second = Host.make(4)
        show_text(first.text)
        show_text(second.text)
      RUBY

      it { is_expected.to eq("u5\nu5\n") }
    end

    context "with a begin that retry runs again" do
      let(:program_text) { <<~RUBY }
        def show_tries(n, label = (i = 0; begin; i = i + 1; l = Label.new("t\#{i}"); raise Boom if i < n; l; rescue Boom; retry; end))
          show_text(label.text)
        end
        show_tries(1)
        show_tries(3)
      RUBY

      it { is_expected.to eq("t1\nt3\n") }
    end

    context "with a loop that rescues an exception in every run" do
      let(:program_text) { <<~RUBY }
        def count(n, label = (i = 0; l = nil; while i < n; i = i + 1; begin; raise Failed.new(7); rescue Failed => e; l = Label.new("\#{e.text}!"); end; end; l))
          show_text(label.text)
        end
        count(1000)
      RUBY

      it { is_expected.to eq("f7!\n") }
    end

    context "with a loop that stores each object in the parameter before it" do
      let(:program_text) { <<~RUBY }
        def fill(kept, n = (i = 0; while i < 3; i = i + 1; kept.text = "k\#{i}"; end; i)) = show(n)
        label = Label.new("none")
        fill(label)
        show_text(label.text)
      RUBY

      it { is_expected.to eq("3\nk3\n") }
    end

    context "with loops in two default values of initialize" do
      let(:program_text) { <<~RUBY }
        class Host
          attr_reader :first, :second
          def initialize(
            n,
            first = (i = 0; f = nil; while i < n; i = i + 1; f = Label.new("a\#{i}"); end; f),
            second = (i = 0; s = first; while i < 2; i = i + 1; s = Label.new("\#{s.text}b\#{i}"); end; s)
          )
            @first = first
            @second = second
          end
        end
        host = Host.new(3)
        show_text(host.first.text)
        show_text(host.second.text)
      RUBY

      it { is_expected.to eq("a3\na3b1b2\n") }
    end

    context "with a loop in a method that super calls again and again" do
      let(:program_text) { <<~RUBY }
        class Upper
          def pick(n, label = (i = 0; l = nil; while i < n; i = i + 1; l = Label.new("s\#{i}"); end; l)) = label
        end
        class Lower < Upper
          def pick(n) = super(n)
        end
        n = 0
        while n < 2
          n = n + 1
          show_text(Lower.new.pick(n).text)
        end
      RUBY

      it { is_expected.to eq("s1\ns2\n") }
    end

    context "with a block whose loop keeps an object" do
      let(:program_text) { <<~RUBY }
        def show_block(n, text = proc { |x| i = 0; l = nil; while i < x; i = i + 1; l = Label.new("p\#{i}"); end; l.text }.call(n)) = show_text(text)
        show_block(2)
      RUBY

      it { is_expected.to eq("p2\n") }
    end

    context "with a proc that the body of the method calls" do
      let(:program_text) { <<~RUBY }
        def show_kept(n, f = (label = Label.new("c\#{n}"); proc { label.text })) = show_text(f.call)
        show_kept(1)
        show_kept(2)
      RUBY

      it { is_expected.to eq("c1\nc2\n") }
    end

    context "with a loop that reads each object in the same run" do
      let(:program_text) { <<~RUBY }
        def count(n, i = (i = 0; while i < n; i = i + 1; show_text(Label.new("o\#{i}").text); end; i)) = show(i)
        count(2)
      RUBY

      it { is_expected.to eq("o1\no2\n2\n") }
    end

    context "with a condition that chooses the object" do
      let(:program_text) { <<~RUBY }
        def show_chosen(n, label = (n < 2 ? Label.new("x\#{n}") : Label.new("y\#{n}"))) = show_text(label.text)
        show_chosen(1)
        show_chosen(2)
      RUBY

      it { is_expected.to eq("x1\ny2\n") }
    end
  end
end

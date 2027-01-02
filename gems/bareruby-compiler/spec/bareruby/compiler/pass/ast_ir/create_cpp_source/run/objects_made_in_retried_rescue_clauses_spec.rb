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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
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
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ReadError < StandardError
      end
      class TextError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class Label
        attr_accessor :text
      end
      # The exception and its string take the place that the earlier exceptions left.
      def fail_and_rescue
        begin
          Primitive.raise_exception(TextError.new("read #{9} failed"))
        rescue TextError => e
          show(e.text)
        end
        nil
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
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
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a return from the rescue clause of a begin with retry and an ensure clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            retry if n < 2
            $label.text = "m#{n}"
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with a return from the rescue clause of a method body with retry and an ensure clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        $count = 0
        def run
          $count = $count + 1
          Primitive.raise_exception(ReadError)
        rescue ReadError
          retry if $count < 2
          $label.text = "m#{$count}"
          return nil
        ensure
          show("ensure")
        end
        run
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with an ensure clause that reads the string after a return from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            $label.text = "m#{n}"
            retry if n < 2
            return nil
          ensure
            show($label.text)
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("m2\nread 9 failed\nm2\n") }
    end

    context "with a break from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          while true
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $label.text = "m#{n}"
              break
            ensure
              show("ensure")
            end
          end
          fail_and_rescue
          show($label.text)
        end
        run(0)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with a next from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        $other = Label.new
        def run
          i = 0
          while i < 2
            i = i + 1
            n = 0
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $other.text = $label.text
              $label.text = "m#{i}#{n}"
              next
            ensure
              show("ensure")
            end
          end
          fail_and_rescue
          show($other.text)
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("ensure\nensure\nread 9 failed\nm12\nm22\n") }
    end

    context "with a return of the program from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        @kept = "none"
        n = 0
        begin
          n = n + 1
          Primitive.raise_exception(ReadError)
        rescue ReadError
          retry if n < 2
          @kept = "m#{n}"
          return
        ensure
          show("ensure")
          text = "re#{"ad"}"
          show(text)
          show(@kept)
        end
      RUBY

      it { is_expected.to eq("ensure\nread\nm2\n") }
    end

    context "with a return from the ensure clause after the return from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            retry if n < 2
            $label.text = "m#{n}"
            return nil
          ensure
            show("ensure")
            return nil
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with a return through the ensure clause of another begin around the begin" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $label.text = "m#{n}"
              return nil
            ensure
              show("inner")
            end
          ensure
            show("outer")
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("inner\nouter\nread 9 failed\nm2\n") }
    end

    context "with a return from a begin and a loop in the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            retry if n < 2
            $label.text = "m#{n}"
            while true
              begin
                return nil
              ensure
                show("inner")
              end
            end
          ensure
            show("outer")
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("inner\nouter\nread 9 failed\nm2\n") }
    end

    context "with a return from a second rescue clause" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError) if n < 3
            Primitive.raise_exception(TextError.new("done"))
          rescue ReadError
            retry
          rescue TextError
            $label.text = "m#{n}"
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm3\n") }
    end

    context "with a next from the rescue clause in a block that a method runs twice" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def twice
          yield(1)
          yield(2)
        end
        def run
          twice do |i|
            n = 0
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $label.text = "m#{i}#{n}"
              next
            ensure
              show("ensure")
            end
          end
        end
        run
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nensure\nread 9 failed\nm22\n") }
    end

    context "with a break from the rescue clause in a block that a recursive method runs" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def count(n, &block)
          yield(n)
          count(n + 1, &block) if n < 2
          nil
        end
        def run
          count(0) do |n|
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $label.text = "m#{n}"
              break nil
            ensure
              show("ensure")
            end
          end
          fail_and_rescue
          show($label.text)
        end
        run
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with a return from the rescue clause in a block that a recursive method runs" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def count(n, &block)
          yield(n)
          count(n + 1, &block) if n < 2
          nil
        end
        def run
          count(0) do |n|
            begin
              n = n + 1
              Primitive.raise_exception(ReadError)
            rescue ReadError
              retry if n < 2
              $label.text = "m#{n}"
              return nil
            ensure
              show("ensure")
            end
          end
          show("not here")
        end
        run
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end

    context "with a string that the rescue clause makes from the string of the exception" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(TextError.new("x#{n}"))
          rescue TextError => e
            retry if n < 2
            $label.text = "<#{e.text}>"
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($label.text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\n<x2>\n") }
    end

    context "with a rescue clause that stores the string in an array" do
      let(:program_text) { <<~'RUBY' }
        $texts = ["a", "b"]
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            $texts[0] = "m#{n}"
            retry if n < 3
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($texts[0])
        show($texts[1])
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm3\nb\n") }
    end

    context "with a rescue clause that makes an array" do
      let(:program_text) { <<~RUBY }
        $numbers = [7, 8]
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            $numbers = [n, 5]
            retry if n < 3
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($numbers[0].to_s)
        show($numbers[1].to_s)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\n3\n5\n") }
    end

    context "with a rescue clause that makes a range" do
      let(:program_text) { <<~RUBY }
        class Range
          def start = @begin
        end
        $range = (0..5)
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            $range = (n..5)
            retry if n < 3
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($range.start.to_s)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\n3\n") }
    end

    context "with a rescue clause that makes an instance that refers to the one before it" do
      let(:program_text) { <<~RUBY }
        class Node
          attr_reader :number, :below
          def initialize(number, below)
            @number = number
            @below = below
          end
        end
        $top = Node.new(0, nil)
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            $top = Node.new(n, $top)
            retry if n < 3
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        node = $top
        while node
          show(node.number.to_s)
          node = node.below
        end
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\n3\n2\n1\n0\n") }
    end

    context "with a rescue clause that makes a lambda and the string that it reads" do
      let(:program_text) { <<~'RUBY' }
        $reader = -> { "none" }
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            text = "m#{n}"
            $reader = -> { "#{text}!" }
            retry if n < 3
            return nil
          ensure
            show("ensure")
          end
        end
        run(0)
        fail_and_rescue
        show($reader.call)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm3!\n") }
    end

    context "with a return of a string that the rescue clause makes" do
      let(:program_text) { <<~'RUBY' }
        def run(n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError)
          rescue ReadError
            retry if n < 2
            return "m#{n}"
          ensure
            show("ensure")
          end
        end
        text = run(0)
        fail_and_rescue
        show(text)
      RUBY

      it { is_expected.to eq("ensure\nread 9 failed\nm2\n") }
    end
  end
end

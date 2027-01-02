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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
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
      class TypeError < StandardError
      end
      class LocalJumpError < StandardError
      end
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class Label
        attr_accessor :text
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

    context "with a raise in a method that nothing calls" do
      let(:program_text) { <<~'RUBY' }
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise after a return" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        def read
          return nil
          Primitive.raise_exception($error)
        end
        read
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise in a method that only a statement after a return calls" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        def fail_to_read = Primitive.raise_exception($error)
        def read
          return nil
          fail_to_read
        end
        read
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise under a condition that is always nil" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        Primitive.raise_exception($error) if nil
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise for a block that no call passes" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        def read
          Primitive.raise_exception($error) if block_given?
          nil
        end
        read
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise in an argument of a safe navigation call on nil" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        class NilClass
          def store(value) = nil
        end
        def fail_to_read = Primitive.raise_exception($error)
        nil&.store(fail_to_read)
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with an ensure clause around a block that never yields to nil" do
      let(:program_text) { <<~RUBY }
        def increment(n) = yield(n) + 1
        def count(n)
          handler = nil
          increment(3) do |x|
            unused = proc { |y| increment(n, &handler) }
            x
          end
          handler = proc { |x| x }
        end
        begin
          count(0)
        ensure
          show("done")
        end
      RUBY

      it { is_expected.to eq("done\n") }
    end

    context "with a raise in a rescue clause that no exception reaches" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        begin
          show("body")
        rescue ReadError
          Primitive.raise_exception($error)
        end
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("body\nnone\nm1\nm2\nm3\n") }
    end

    context "with a raise in a lambda that nothing calls" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        failing = -> { Primitive.raise_exception($error) }
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise after a next in a block" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        def give(n, &block)
          yield n
        end
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
          give(i) { |n| next n; Primitive.raise_exception($error) }
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise after a return in a lambda" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        read = ->(n) { return n; Primitive.raise_exception($error) }
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
          read.call(i)
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a return in a block of the program and a raise in a method that nothing calls" do
      let(:program_text) { <<~'RUBY' }
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        def give(n, &block)
          yield n
          show("next")
        end
        $label = Label.new
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
          give(i) { |n| return if 2 < n }
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nnext\nm1\nnext\nm2\n") }
    end

    context "with a return in a block that never runs and whose LocalJumpError keeps the object of the strings" do
      let(:program_text) { <<~'RUBY' }
        $label = Label.new
        class LocalJumpError
          def initialize = @label = $label
        end
        def give(&block) = yield
        def read
          return nil
          give { return nil }
        end
        read
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a call that never runs and whose exception keeps the object of the strings" do
      let(:program_text) { <<~'RUBY' }
        class TypeError
          attr_reader :label
          def initialize = @label = $label
        end
        $label = Label.new
        def read
          return nil
          show($label.text)
        end
        read
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a call that never runs and whose exception raises another one" do
      let(:program_text) { <<~'RUBY' }
        $error = ReadError.new("error")
        class TypeError
          def initialize = Primitive.raise_exception($error)
        end
        $label = Label.new
        def read
          return nil
          show($label.text)
        end
        read
        i = 0
        while i < 3
          i = i + 1
          show($label.text || "none")
          $label.text = "m#{i}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise that never runs and that takes the string of a loop" do
      let(:program_text) { <<~'RUBY' }
        def read(label)
          i = 0
          while i < 3
            i = i + 1
            show(label.text || "none")
            label.text = "m#{i}"
          end
          show(label.text || "none")
          return nil
          Primitive.raise_exception(ReadError.new(label.text))
        end
        read(Label.new)
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a raise that never runs and that takes the string of the method" do
      let(:program_text) { <<~'RUBY' }
        def read(n)
          text = "m#{n}"
          show(text)
          return nil
          Primitive.raise_exception(ReadError.new(text))
        end
        read(1)
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with rescue clauses that never run and that assign to the same variable" do
      let(:program_text) { <<~RUBY }
        class Node
          attr_reader :value
          def initialize(value) = @value = value
        end
        class Holder
          attr_accessor :node
        end
        class NodeError < StandardError
          attr_reader :node
          def initialize(node) = @node = node
        end
        def store(holder, n)
          show("start")
          return nil
          begin
            Primitive.raise_exception(NodeError.new(holder.node)) if n < 1
          rescue NodeError => e
            node = e.node
            show(node ? node.value.to_s : "none")
          ensure
            begin
              made = Node.new(n)
              Primitive.raise_exception(NodeError.new(made)) if n < 1
            rescue NodeError => e
              node = e.node
              holder.node = made
            end
          end
          nil
        end
        store(Holder.new, 1)
      RUBY

      it { is_expected.to eq("start\n") }
    end

    context "with a class variable that keeps the object of the strings" do
      let(:program_text) { <<~'RUBY' }
        class Keeper
          @@label = Label.new
          def read
            i = 0
            while i < 3
              i = i + 1
              show(@@label.text || "none")
              @@label.text = "m#{i}"
            end
            show(@@label.text || "none")
          end
        end
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        Keeper.new.read
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a constant that keeps the object of the strings" do
      let(:program_text) { <<~'RUBY' }
        LABEL = Label.new
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        i = 0
        while i < 3
          i = i + 1
          show(LABEL.text || "none")
          LABEL.text = "m#{i}"
        end
        show(LABEL.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with an instance variable of a class that keeps the object of the strings" do
      let(:program_text) { <<~'RUBY' }
        class Keeper
          def self.read
            @label = Label.new
            i = 0
            while i < 3
              i = i + 1
              show(@label.text || "none")
              @label.text = "m#{i}"
            end
            show(@label.text || "none")
          end
        end
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        Keeper.read
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a block that a loop calls" do
      let(:program_text) { <<~'RUBY' }
        def three_times
          i = 0
          while i < 3
            i = i + 1
            yield(i)
          end
        end
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        $label = Label.new
        three_times do |n|
          show($label.text || "none")
          $label.text = "m#{n}"
        end
        show($label.text || "none")
      RUBY

      it { is_expected.to eq("none\nm1\nm2\nm3\n") }
    end

    context "with a list that a loop makes longer" do
      let(:program_text) { <<~RUBY }
        class Node
          attr_reader :value, :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        def fail_to_read = Primitive.raise_exception(ReadError, "error")
        $list = nil
        i = 0
        while i < 3
          i = i + 1
          $list = Node.new(i, $list)
        end
        node = $list
        i = 0
        while i < 3
          i = i + 1
          show(node ? node.value.to_s : "none")
          node = node&.rest
        end
      RUBY

      it { is_expected.to eq("3\n2\n1\n") }
    end

    context "with long strings and another raise that runs" do
      let(:long_text) { "0123456789" * 10 }
      let(:program_text) { <<~RUBY }
        def fail_to_read = Primitive.raise_exception(ReadError, "unused")
        begin
          Primitive.raise_exception(ReadError, "error")
        rescue ReadError => e
          show(e.text)
        end
        $first = Label.new
        $second = Label.new
        $third = Label.new
        i = 0
        while i < 3
          i = i + 1
          $first.text = "#{long_text}\#{1}"
          $second.text = "#{long_text}\#{2}"
          $third.text = "#{long_text}\#{i}"
        end
        show($first.text || "none")
        show($second.text || "none")
        show($third.text || "none")
      RUBY

      it { is_expected.to eq("error\n#{long_text}1\n#{long_text}2\n#{long_text}3\n") }
    end

    context "with long strings and a raise after a break in a block" do
      let(:long_text) { "0123456789" * 10 }
      let(:program_text) { <<~RUBY }
        $error = ReadError.new("error")
        def give(n, &block)
          yield n
        end
        $first = Label.new
        $second = Label.new
        $third = Label.new
        i = 0
        while i < 3
          i = i + 1
          $first.text = "#{long_text}\#{1}"
          $second.text = "#{long_text}\#{2}"
          $third.text = "#{long_text}\#{i}"
          give(i) { |n| break n; Primitive.raise_exception($error) }
        end
        show($first.text || "none")
        show($second.text || "none")
        show($third.text || "none")
      RUBY

      it { is_expected.to eq("#{long_text}1\n#{long_text}2\n#{long_text}3\n") }
    end

    context "with long strings and a raise after a call whose block always returns" do
      let(:long_text) { "0123456789" * 10 }
      let(:program_text) { <<~RUBY }
        $error = ReadError.new("error")
        def give(n, &block)
          yield n
        end
        def read(value)
          give(value) { |n| return n }
          Primitive.raise_exception($error)
        end
        $first = Label.new
        $second = Label.new
        $third = Label.new
        i = 0
        while i < 3
          i = i + 1
          $first.text = "#{long_text}\#{1}"
          $second.text = "#{long_text}\#{2}"
          $third.text = "#{long_text}\#{i}"
          read(i)
        end
        show($first.text || "none")
        show($second.text || "none")
        show($third.text || "none")
      RUBY

      it { is_expected.to eq("#{long_text}1\n#{long_text}2\n#{long_text}3\n") }
    end
  end
end

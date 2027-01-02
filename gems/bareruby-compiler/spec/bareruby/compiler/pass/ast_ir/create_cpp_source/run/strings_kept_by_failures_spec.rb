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
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class NilClass
        def twice(more) = 1
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        def twice = 2
      end
      class Exception
      end
      class StandardError < Exception
      end
      class ArgumentError < StandardError
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class TypeError < StandardError
      end
      class Node
        attr_accessor :value, :rest
        def initialize(value, rest)
          @value = value
          @rest = rest
        end
      end
      class Holder
        attr_accessor :list, :name
      end
      # The calls take the places that the earlier calls left.
      def overwrite(n)
        return nil if n == 0
        Node.new("w#{n}", overwrite(n - 1))
      end
      def number(n) = n == 0 ? 1 : nil
      # The method of nil takes an argument, so the call fails with an ArgumentError.
      def fail(n)
        $count = n
        number(n).twice
        nil
      end
      $kept = Holder.new
      $count = 0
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
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a failure whose exception stores a string in an object" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil) = $kept.name = "m#{$count}"
        end
        begin
          fail(1)
        rescue ArgumentError
          overwrite(9)
        end
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with failures in a loop whose exceptions store strings in a list" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil) = $kept.list = Node.new("m#{$count}", $kept.list)
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue ArgumentError
            overwrite(9)
          end
          i += 1
        end
        node = $kept.list
        while node
          show(node.value)
          node = node.rest
        end
      RUBY

      it { is_expected.to eq("m3\nm2\nm1\n") }
    end

    context "with a method that rescues the failure and then calls itself" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil) = $kept.name = "m#{$count}"
        end
        def descend(n)
          return nil if n == 0
          begin
            fail(n)
          rescue ArgumentError
            overwrite(3)
          end
          descend(n - 1)
          nil
        end
        descend(3)
        overwrite(9)
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("m1\n") }
    end

    context "with a failure that leaves a method through an ensure clause" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil) = $kept.name = "m#{$count}"
        end
        def ensured
          begin
            fail(2)
          ensure
            overwrite(3)
          end
          nil
        end
        begin
          ensured
        rescue ArgumentError
          overwrite(9)
        end
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("m2\n") }
    end

    context "with a failure whose exception stores an array of strings" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil) = $texts = ["a#{$count}", "b#{$count}"]
        end
        begin
          fail(1)
        rescue ArgumentError
          overwrite(9)
        end
        texts = $texts
        show(texts[1] || "") if texts
      RUBY

      it { is_expected.to eq("b1\n") }
    end

    context "with a failure whose exception stores a lambda that captures a string" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            text = "p#{$count}"
            $action = -> { text }
          end
        end
        begin
          fail(1)
        rescue ArgumentError
          overwrite(9)
        end
        action = $action
        show(action.call) if action
      RUBY

      it { is_expected.to eq("p1\n") }
    end

    context "with an operand that is nil and an exception that stores a string" do
      let(:program_text) { <<~'RUBY' }
        class TypeError
          def initialize(message = nil) = $kept.name = "t#{$count}"
        end
        def add(n)
          1 + number(n)
          nil
        end
        begin
          add(1)
        rescue TypeError
          overwrite(9)
        end
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("t0\n") }
    end

    context "with a failure that never runs the initialize that stores a string" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(first, second) = $kept.name = "m#{$count}"
        end
        fail(0)
        begin
          Primitive.raise_exception(ArgumentError.new(1, 2))
        rescue ArgumentError
          overwrite(9)
        end
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("m0\n") }
      it { expect(files.fetch("main.cpp")).to include("::BareRuby::moving::leave({}, ") }
    end
  end
end

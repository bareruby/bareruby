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
        def add(first, second) = 1
      end
      class Integer
        Primitive.native_def :add, function: :plus, returns: Int, parameters: { self: Int, other: Int }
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
        attr_reader :text
      end
      class LimitError < StandardError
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
      # The number of the strings ends the loop also when a broken list goes on forever.
      def show_list
        count = 0
        node = $kept.list
        while node
          show(node.value)
          node = node.rest
          count += 1
          node = nil if count == 9
        end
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

    context "with exceptions that store strings in a list and then fail with another class" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            1 + number($count)
          end
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue TypeError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("m3\nm2\nm1\n") }
    end

    context "with exceptions that store strings in a list and then raise another class" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            Primitive.raise_exception(LimitError)
          end
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue LimitError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("m3\nm2\nm1\n") }
    end

    context "with an exception that stores a string and calls a method that raises another class" do
      let(:program_text) { <<~'RUBY' }
        def reject = Primitive.raise_exception(LimitError)
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            $kept.check
          end
        end
        class Holder
          def check = reject
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue LimitError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("m3\nm2\nm1\n") }
    end

    context "with an exception whose initialize fails with a class that stores strings too" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            1 + number($count)
          end
        end
        class TypeError
          def initialize(message = nil)
            $kept.list = Node.new("t#{$count}", $kept.list)
            @text = "own#{$count}"
          end
        end
        i = 1
        while i < 3
          begin
            fail(i)
          rescue TypeError => e
            overwrite(9)
            show(e.text || "")
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("own1\nown2\nt2\nm2\nt1\nm1\n") }
    end

    context "with an exception that raises another class only in some calls" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            Primitive.raise_exception(LimitError) if $count == 2
          end
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue LimitError
            overwrite(9)
          rescue ArgumentError
            overwrite(8)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("m3\nm2\nm1\n") }
    end

    # The area of the exceptions has 256 bytes, so the nodes that outlive the exception need a room outside it.
    context "with a statement of two failures whose exceptions keep their values in different places" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          attr_reader :node
          def initialize(message = nil)
            i = 0
            while i < 3
              i += 1
              @node = Node.new("a#{$count}", nil)
            end
            Primitive.raise_exception(TypeError) if $count == 2
          end
        end
        class TypeError
          def initialize(message = nil)
            i = 0
            while i < 2
              i += 1
              $kept.list = Node.new("t", $kept.list)
            end
          end
        end
        def add(n)
          $count = n
          (n < 3 ? nil : n).add(number(n))
          nil
        end
        def show_value(node)
          show(node.value) if node
          nil
        end
        i = 1
        while i < 4
          begin
            add(i)
          rescue ArgumentError => e
            overwrite(9)
            show_value(e.node)
          rescue TypeError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("a1\nt\nt\nt\nt\n") }
      it { expect(files.fetch("main.cpp")).to match(/Frame frame_\d+\{&region_\d+, ::BareRuby::exception_top\}/) }
    end

    context "with a statement of two failures whose exceptions fail with another class" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("a#{$count}", $kept.list)
            Primitive.raise_exception(LimitError)
          end
        end
        class TypeError
          def initialize(message = nil)
            $kept.list = Node.new("t#{$count}", $kept.list)
            Primitive.raise_exception(LimitError)
          end
        end
        def attempt(n)
          $count = n
          (n < 3 ? nil : n).add(number(n))
          nil
        end
        i = 1
        while i < 4
          begin
            attempt(i)
          rescue LimitError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("t3\na2\na1\n") }
      it { expect(files.fetch("main.cpp")).not_to match(/leave\(\{contents_\d+, contents_\d+\}/) }
    end

    context "with an argument that raises a stored exception before the call can fail" do
      let(:program_text) { <<~'RUBY' }
        class LimitError
          attr_accessor :text
          def initialize(message = nil) = nil
        end
        class ArgumentError
          def initialize(message = nil)
            $kept.list = Node.new("m#{$count}", $kept.list)
            1 + number($count)
          end
        end
        class Link
          attr_reader :error, :rest
          def initialize(error, rest)
            @error = error
            @rest = rest
          end
        end
        def store_errors
          i = 0
          while i < 2
            i += 1
            $errors = Link.new(LimitError.new, $errors)
          end
          nil
        end
        def checked(n)
          errors = $errors
          error = errors.error if errors
          error.text = "s#{n}" if error
          Primitive.raise_exception(error) if error && n == 2
          n
        end
        def add(n)
          $count = n
          number(n - 1).add(checked(n))
          nil
        end
        $errors = nil
        store_errors
        i = 1
        while i < 4
          begin
            add(i)
          rescue LimitError => e
            overwrite(9)
            show(e.text || "")
          rescue TypeError
            overwrite(9)
          end
          i += 1
        end
        show_list
      RUBY

      it { is_expected.to eq("s2\nm3\n") }
    end

    context "with an initialize that rescues the exception that it raises" do
      let(:program_text) { <<~'RUBY' }
        class ArgumentError
          def initialize(message = nil)
            $text = "m#{5}"
            begin
              Primitive.raise_exception(LimitError)
            rescue LimitError
              overwrite(2)
            end
          end
        end
        begin
          fail(1)
        rescue ArgumentError
          overwrite(9)
        end
        show($text || "")
      RUBY

      it { is_expected.to eq("m5\n") }
      it { expect(files.fetch("main.cpp")).to match(/catch \(::BareRuby::aot::ArgumentError_\d+\*\) \{/) }
    end
  end
end

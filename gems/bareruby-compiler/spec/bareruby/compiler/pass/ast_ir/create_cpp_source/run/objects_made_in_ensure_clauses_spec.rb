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
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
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
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      class Label
        attr_accessor :text
      end
      # The exception and its string take the place that the earlier exceptions left.
      def fail_to_read(n) = Primitive.raise_exception(ReadError, "read #{n} failed")
      def fail_and_rescue
        begin
          fail_to_read(9)
        rescue ReadError => e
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

    context "with an ensure clause that stores a string after retry" do
      let(:program_text) { <<~'RUBY' }
        def store(label, n)
          tries = 0
          begin
            Primitive.raise_exception(ReadError, label.text)
          rescue ReadError => e
            show(e.text || "none")
            tries = tries + 1
            retry if tries < 2
          ensure
            label.text = "m#{n}"
          end
          fail_and_rescue
        end
        label = Label.new
        store(label, 5)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nread 9 failed\nm5\n") }
    end

    context "with an ensure clause that stores a string after retry and a return from the rescue clause" do
      let(:program_text) { <<~'RUBY' }
        def store(label, n)
          tries = 0
          begin
            Primitive.raise_exception(ReadError, label.text)
          rescue ReadError => e
            show(e.text || "none")
            tries = tries + 1
            retry if tries < 2
            return nil
          ensure
            label.text = "m#{n}"
          end
        end
        label = Label.new
        store(label, 5)
        fail_and_rescue
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nread 9 failed\nm5\n") }
    end

    context "with an ensure clause that assigns a string to a local variable after retry" do
      let(:program_text) { <<~'RUBY' }
        def read(label, n)
          text = "none"
          tries = 0
          begin
            Primitive.raise_exception(ReadError, text)
          rescue ReadError => e
            show(e.text)
            tries = tries + 1
            retry if tries < 2
          ensure
            text = "m#{n}"
          end
          fail_and_rescue
          label.text = text
        end
        label = Label.new
        read(label, 5)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nread 9 failed\nm5\n") }
    end

    context "with an ensure clause of the program that stores a string after retry" do
      let(:program_text) { <<~'RUBY' }
        label = Label.new
        tries = 0
        begin
          Primitive.raise_exception(ReadError, label.text)
        rescue ReadError => e
          show(e.text || "none")
          tries = tries + 1
          retry if tries < 2
        ensure
          label.text = "m#{tries}"
        end
        fail_and_rescue
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nread 9 failed\nm2\n") }
    end

    context "with an ensure clause that stores a string after retry in every run of a loop" do
      let(:program_text) { <<~'RUBY' }
        def store(label, n)
          i = 0
          while i < n
            i = i + 1
            tries = 0
            begin
              Primitive.raise_exception(ReadError, label.text)
            rescue ReadError => e
              show(e.text || "none")
              tries = tries + 1
              retry if tries < 2
            ensure
              label.text = "m#{i}"
            end
            fail_and_rescue
          end
        end
        label = Label.new
        store(label, 3)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nread 9 failed\nm1\nm1\nread 9 failed\nm2\nm2\nread 9 failed\nm3\n") }
    end

    context "with an ensure clause that adds to the string that the rescue clause stored before retry" do
      let(:program_text) { <<~'RUBY' }
        def store(label, n)
          tries = 0
          begin
            Primitive.raise_exception(ReadError, label.text)
          rescue ReadError => e
            show(e.text || "none")
            tries = tries + 1
            label.text = "r#{tries}"
            retry if tries < 3
          ensure
            label.text = "#{label.text}m#{n}"
          end
          fail_and_rescue
        end
        label = Label.new
        store(label, 5)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nr1\nr2\nread 9 failed\nr3m5\n") }
    end

    context "with a begin in an ensure clause that has retry and an ensure clause of its own" do
      let(:program_text) { <<~'RUBY' }
        def store(label, n)
          first = 0
          second = 0
          begin
            first = first + 1
            Primitive.raise_exception(ReadError, label.text) if first < 3
          rescue ReadError => e
            show(e.text || "none")
            retry
          ensure
            begin
              Primitive.raise_exception(ReadError, label.text)
            rescue ReadError => e
              show(e.text || "none")
              second = second + 1
              label.text = "r#{second}"
              retry if second < 3
            ensure
              label.text = "m#{n}"
            end
          end
          fail_and_rescue
        end
        label = Label.new
        store(label, 5)
        show(label.text)
      RUBY

      it { is_expected.to eq("none\nnone\nnone\nr1\nr2\nread 9 failed\nm5\n") }
    end

    context "with an ensure clause that adds an object to a list after retry" do
      let(:program_text) { <<~RUBY }
        class Node
          attr_reader :number, :rest
          def initialize(number, rest)
            @number = number
            @rest = rest
          end
        end
        class List
          attr_accessor :head
        end
        class NodeError < StandardError
          attr_reader :node
          def initialize(node) = @node = node
        end
        def show_node(node) = show(node ? node.number.to_s : "none")
        def fail_with(node)
          begin
            Primitive.raise_exception(NodeError.new(node))
          rescue NodeError => e
            show_node(e.node)
          end
          nil
        end
        def add(list, n)
          tries = 0
          begin
            Primitive.raise_exception(NodeError.new(list.head))
          rescue NodeError => e
            show_node(e.node)
            tries = tries + 1
            retry if tries < 2
          ensure
            list.head = Node.new(n, list.head)
          end
          fail_with(Node.new(9, nil))
        end
        list = List.new
        add(list, 1)
        add(list, 2)
        show_node(list.head)
        show_node(list.head.rest)
      RUBY

      it { is_expected.to eq("none\nnone\n9\n1\n1\n9\n2\n1\n") }
    end
  end
end

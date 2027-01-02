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
        Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        def raise(...) = Primitive.raise_exception(...)
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class NilClass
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
      class Boom < Exception
      end
      class Other < Exception
      end
      def pass(number, &block) = block.call(number)
      def fail_always = raise(Boom)
      def twice
        yield
        yield
        nil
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
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a block in an ensure clause after a begin that never raises" do
      let(:program_text) { <<~RUBY }
        def run(number)
          text = "a"
          begin
            nil
          rescue Boom
            show(2)
          ensure
            index = 0
            while index < 2
              index += 1
              twice { text = "b\#{number}" }
            end
          end
          show(text)
        end
        run(1)
      RUBY

      it { is_expected.to eq("b1\n") }
    end

    context "with a block in a rescue clause that no exception reaches" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          begin
            show(text)
          rescue Boom
            pass(1) { |number| text = "b\#{number}" }
          end
        end
        run("c")
      RUBY

      it { is_expected.to eq("a3\n") }
    end

    context "with a block in a rescue clause for another exception" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          begin
            raise Boom
          rescue Other
            pass(1) { |number| text = "b\#{number}" }
          rescue Boom
            show(5)
          end
          show(text)
        end
        run("c")
      RUBY

      it { is_expected.to eq("5\na3\n") }
    end

    context "with a lambda that only code after a return returns" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          show(text)
          return nil
          -> { show(text) }
        end
        run("b")
      RUBY

      it { is_expected.to eq("a3\n") }
    end

    context "with a block after a call that always raises" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
            begin
              fail_always
              pass(1) { |number| text = "b\#{number}" }
            rescue Boom
              show(5) if index < 2
            end
          end
          show(text)
        end
        run("c")
      RUBY

      it { is_expected.to eq("5\na3\n") }
    end

    context "with a block on the side of block_given? that never runs" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          if block_given?
            pass(1) { |number| text = "b\#{number}" }
          else
            show(text)
          end
        end
        run("b")
      RUBY

      it { is_expected.to eq("a3\n") }
    end

    context "with a block in an initialize that never runs it" do
      let(:program_text) { <<~RUBY }
        class Failure < Exception
          def initialize(text)
            index = 0
            while index < 3
              index += 1
              text = "a\#{index}"
            end
            begin
              show(text)
            rescue Boom
              pass(1) { |number| text = "b\#{number}" }
            end
          end
        end
        def run
          raise Failure, "b"
        rescue Failure
          show(5)
        end
        run
      RUBY

      it { is_expected.to eq("a3\n5\n") }
    end

    context "with a lambda that runs next to one that never does" do
      let(:program_text) { <<~RUBY }
        def run(text)
          reader = -> { show(text) }
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          begin
            reader.call
          rescue Boom
            pass(1) { |number| text = "b\#{number}" }
          end
        end
        run("c")
      RUBY

      it { is_expected.to eq("a3\n") }
    end

    context "with a block in an expanded block that assigns a variable of the method" do
      let(:program_text) { <<~RUBY }
        def once(number)
          yield(number)
          nil
        end
        def run(number)
          text = "a"
          once(number) do |count|
            inner = "b"
            pass(count) { |value| inner = "c\#{value}"; text = inner }
            show(inner)
          end
          show(text)
        end
        run(1)
      RUBY

      it { is_expected.to eq("c1\nc1\n") }
    end

    context "with a lambda that never runs next to one that uses no variable" do
      let(:program_text) { <<~RUBY }
        def run(text)
          index = 0
          while index < 3
            index += 1
            text = "a\#{index}"
          end
          show(-> { 5 }.call)
          show(text)
          return nil
          -> { show(text) }
        end
        run("b")
      RUBY

      it { expect(files.fetch("moving.hpp")).not_to include("Proc") }
    end
  end
end

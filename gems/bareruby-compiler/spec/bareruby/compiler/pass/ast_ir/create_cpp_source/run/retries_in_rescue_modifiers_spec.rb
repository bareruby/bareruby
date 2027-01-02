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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Counter
        attr_reader :count
        def initialize = @count = 0
        # Raises at each call before the call number "last".
        def reach(last)
          @count = @count + 1
          show(@count)
          raise(StandardError) if @count < last
          @count
        end
      end
      class Node
        attr_reader :value, :rest
        def initialize(value, rest)
          @value = value
          @rest = rest
        end
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a retry in the rescue expression of an assigned value" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        x = (counter.reach(3) rescue retry)
        show(x + 10)
      RUBY

      it { is_expected.to eq("1\n2\n3\n13\n") }
    end

    context "with a rescue expression that retries until a limit" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        x = (counter.reach(9) rescue (counter.count < 3 ? retry : 20))
        show(x)
      RUBY

      it { is_expected.to eq("1\n2\n3\n20\n") }
    end

    context "with a retry in a rescue modifier in a rescue clause" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        begin
          show(10)
          counter.reach(2)
        rescue StandardError => e
          tries = 0
          x = ((tries = tries + 1; show(tries + 20); raise(e) if tries < 3; tries) rescue retry)
          show(x + 30)
        end
      RUBY

      it { is_expected.to eq("10\n1\n21\n22\n23\n33\n") }
    end

    context "with a retry after a rescue modifier in the rescue expression of another one" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        x = (counter.reach(3) rescue ((show(10) rescue retry); retry))
        show(x + 20)
      RUBY

      it { is_expected.to eq("1\n10\n2\n10\n3\n23\n") }
    end

    context "with a retry in a rescue modifier in a block" do
      let(:program_text) { <<~RUBY }
        def twice
          yield 2
          yield 5
        end
        counter = Counter.new
        twice do |last|
          x = (counter.reach(last) rescue retry)
          show(x + 10)
        end
      RUBY

      it { is_expected.to eq("1\n2\n12\n3\n4\n5\n15\n") }
    end

    context "with a retry in a rescue modifier in a lambda" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        reach = lambda { counter.reach(3) rescue retry }
        show(reach.call + 10)
      RUBY

      it { is_expected.to eq("1\n2\n3\n13\n") }
    end

    context "with a retry in a rescue modifier in an ensure clause" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        begin
          show(10)
        ensure
          x = (counter.reach(3) rescue retry)
          show(x + 20)
        end
      RUBY

      it { is_expected.to eq("10\n1\n2\n3\n23\n") }
    end

    context "with a retry in a rescue modifier whose expression keeps an object at each run" do
      let(:program_text) { <<~RUBY }
        counter = Counter.new
        list = nil
        (list = Node.new(counter.count + 10, list); counter.reach(3)) rescue retry
        while list
          show(list.value)
          list = list.rest
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n12\n11\n10\n") }
    end
  end
end

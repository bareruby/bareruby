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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Node
        attr_accessor :value
        def initialize(value)
          @value = value
        end
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that calls itself in a loop and stores a node in a global variable in its last call" do
      let(:program_text) { <<~RUBY }
        def fill(depth, value)
          if depth < 1
            $kept = Node.new(value)
            return
          end
          i = 0
          while i < 2
            i = i + 1
            earlier = $kept
            fill(depth - 1, value + i)
            show(earlier.value)
          end
          nil
        end
        $kept = Node.new(0)
        fill(2, 10)
        show($kept.value)
      RUBY

      it { is_expected.to eq("0\n12\n0\n13\n13\n13\n14\n") }
    end

    context "with two methods that call each other in loops" do
      let(:program_text) { <<~RUBY }
        def fill(depth, value)
          if depth < 1
            $kept = Node.new(value)
            return
          end
          i = 0
          while i < 2
            i = i + 1
            earlier = $kept
            refill(depth, value + i)
            show(earlier.value)
          end
          nil
        end
        def refill(depth, value)
          i = 0
          while i < 2
            i = i + 1
            earlier = $kept
            fill(depth - 1, value + 10)
            show(earlier.value)
          end
          nil
        end
        $kept = Node.new(0)
        fill(1, 100)
        show($kept.value)
      RUBY

      it { is_expected.to eq("0\n111\n0\n111\n112\n111\n112\n") }
    end

    context "with a method that returns one of the nodes that it takes from itself in a loop" do
      let(:program_text) { <<~RUBY }
        def make(depth, value)
          return Node.new(value) if depth < 1
          kept = Node.new(value)
          i = 0
          while i < 2
            i = i + 1
            node = make(depth - 1, value + i)
            show(kept.value)
            kept = node
          end
          kept
        end
        show(make(2, 10).value)
      RUBY

      it { is_expected.to eq("11\n12\n10\n12\n13\n13\n14\n") }
    end

    context "with a method that calls itself in a loop after a method that raises an exception in a loop" do
      let(:program_text) { <<~RUBY }
        class Oops < StandardError
          attr_reader :node
          def initialize(node)
            @node = node
          end
        end
        def step(depth, value)
          i = 0
          while i < 2
            i = i + 1
            $kept = Node.new(value + i)
            Primitive.raise_exception(Oops.new(Node.new(value + 50))) if depth < 1
          end
          $kept = Node.new(value + 9)
          nil
        end
        def run(depth, value)
          return if depth < 0
          i = 0
          while i < 2
            i = i + 1
            begin
              step(depth, value + i)
            rescue Oops => e
              show(e.node.value)
            end
            earlier = $kept
            run(depth - 1, value + 100)
            show(earlier.value)
          end
          nil
        end
        run(1, 100)
        show($kept.value)
      RUBY

      it { is_expected.to eq("251\n202\n252\n203\n110\n251\n202\n252\n203\n111\n203\n") }
    end
  end
end

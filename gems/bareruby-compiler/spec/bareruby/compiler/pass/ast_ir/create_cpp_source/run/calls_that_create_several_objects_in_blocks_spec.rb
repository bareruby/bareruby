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
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Node
        attr_reader :value
        def initialize(value)
          @value = value
        end
      end
      class Runner
        def run_with_call(&block)
          i = 0
          while i < 3
            i = i + 1
            block.call(i)
          end
          nil
        end
        def run_with_yield
          @running = true
          i = 0
          while i < 3
            i = i + 1
            yield i
          end
          nil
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

    context "with a call that creates a node for a captured variable and one for a global variable" do
      let(:program_text) { <<~RUBY }
        def make(value)
          $kept = Node.new(value + 10)
          Node.new(value + 20)
        end
        def renew(runner)
          last = Node.new(20)
          runner.run_with_call do |i|
            earlier = last
            earlier_kept = $kept
            last = make(i)
            show(earlier.value)
            show(earlier_kept.value)
          end
          show(last.value)
          nil
        end
        $kept = Node.new(10)
        renew(Runner.new)
        show($kept.value)
      RUBY

      it { is_expected.to eq("20\n10\n21\n11\n22\n12\n23\n13\n") }
    end

    context "with a call that creates a node for self and one that only the block reads" do
      let(:program_text) { <<~RUBY }
        class Watcher
          attr_accessor :last
          def make(value)
            @last = Node.new(value + 10)
            Node.new(value + 20)
          end
          def watch(runner)
            runner.run_with_yield do |i|
              earlier = @last
              show(make(i).value)
              show(earlier.value)
            end
          end
        end
        watcher = Watcher.new
        watcher.last = Node.new(10)
        watcher.watch(Runner.new)
        show(watcher.last.value)
      RUBY

      it { is_expected.to eq("21\n10\n22\n11\n23\n12\n13\n") }
    end
  end
end

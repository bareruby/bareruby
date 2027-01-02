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
      class Node
        attr_accessor :value, :rest
        def initialize(value)
          @value = value
        end
      end
      def twice
        yield 1
        yield 2
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a loop that replaces an object after a block that captures it" do
      let(:program_text) { <<~RUBY }
        $kept = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          twice do |z|
            earlier = $kept
            twice { |y| show(earlier.value) }
          end
          $kept = Node.new(i)
        end
        show($kept.value)
      RUBY

      it { is_expected.to eq("0\n0\n0\n0\n1\n1\n1\n1\n2\n2\n2\n2\n3\n") }
    end

    context "with a loop that replaces an object before a block that captures it" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          i = i + 1
          $kept = Node.new(i)
          twice do |z|
            earlier = $kept
            twice { |y| show(earlier.value) }
          end
        end
      RUBY

      it { is_expected.to eq("1\n1\n1\n1\n2\n2\n2\n2\n3\n3\n3\n3\n") }
    end

    context "with a block that replaces an object between two blocks that capture its variable" do
      let(:program_text) { <<~RUBY }
        $kept = Node.new(0)
        i = 0
        while i < 2
          i = i + 1
          twice do |z|
            earlier = $kept
            $kept = Node.new(i + z)
            twice { |y| show(earlier.value) }
          end
        end
        show($kept.value)
      RUBY

      it { is_expected.to eq("0\n0\n2\n2\n3\n3\n3\n3\n4\n") }
    end

    context "with a loop that adds an object to a list after a block that captures it" do
      let(:program_text) { <<~RUBY }
        list = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          twice do |z|
            last = list
            twice { |y| show(last.value) }
          end
          node = Node.new(i)
          node.rest = list
          list = node
        end
        show(list.rest.rest.rest.value)
      RUBY

      it { is_expected.to eq("0\n0\n0\n0\n1\n1\n1\n1\n2\n2\n2\n2\n0\n") }
    end

    context "with a lambda that only a part of the loop calls" do
      let(:program_text) { <<~RUBY }
        $kept = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          if i < 3
            read = nil
            twice do |z|
              earlier = $kept
              read = lambda { show(earlier.value) }
            end
            read.call
          end
          $kept = Node.new(i)
        end
        show($kept.value)
      RUBY

      it { is_expected.to eq("0\n1\n3\n") }
    end

    context "with a lambda that a global variable keeps until the next run of the loop" do
      let(:program_text) { <<~RUBY }
        $read = lambda { show(0) }
        i = 0
        while i < 3
          i = i + 1
          $kept = Node.new(i)
          $read.call
          twice do |z|
            earlier = $kept
            $read = lambda { show(earlier.value) }
          end
        end
        $read.call
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a lambda that a global variable keeps after a loop" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          i = i + 1
          $kept = Node.new(i)
        end
        twice do |z|
          earlier = $kept
          $read = lambda { show(earlier.value) }
        end
        $read.call
      RUBY

      it { is_expected.to eq("3\n") }
    end
  end
end

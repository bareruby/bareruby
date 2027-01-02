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
      class NilClass
        def value = 0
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
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a constant outside every class" do
      let(:program_text) { <<~RUBY }
        KEPT = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          earlier = KEPT.rest
          KEPT.rest = Node.new(i)
          show(earlier.value)
        end
        show(KEPT.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant in the body of a class" do
      let(:program_text) { <<~RUBY }
        class Keeper
          KEPT = Node.new(0)
          def replace(value)
            earlier = KEPT.rest
            KEPT.rest = Node.new(value)
            show(earlier.value)
            nil
          end
          def last = KEPT.rest.value
        end
        keeper = Keeper.new
        i = 0
        while i < 3
          i = i + 1
          keeper.replace(i)
        end
        show(keeper.last)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant in the body of a singleton class" do
      let(:program_text) { <<~RUBY }
        class Keeper
          class << self
            KEPT = Node.new(0)
            def kept = KEPT
          end
        end
        i = 0
        while i < 3
          i = i + 1
          earlier = Keeper.kept.rest
          Keeper.kept.rest = Node.new(i)
          show(earlier.value)
        end
        show(Keeper.kept.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant that an assignment outside its class creates" do
      let(:program_text) { <<~RUBY }
        class Keeper
        end
        Keeper::KEPT = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          earlier = Keeper::KEPT.rest
          Keeper::KEPT.rest = Node.new(i)
          show(earlier.value)
        end
        show(Keeper::KEPT.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant of a class whose own constant can hold nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
        end
        Keeper = nil if 1 < 0
        Keeper::KEPT = Node.new(0)
        i = 0
        while i < 3
          i = i + 1
          earlier = Keeper::KEPT.rest
          Keeper::KEPT.rest = Node.new(i)
          show(earlier.value)
        end
        show(Keeper::KEPT.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant of Object that the body of a class assigns" do
      let(:program_text) { <<~RUBY }
        class Keeper
          ::KEPT = Node.new(0)
        end
        i = 0
        while i < 3
          i = i + 1
          earlier = KEPT.rest
          KEPT.rest = Node.new(i)
          show(earlier.value)
        end
        show(KEPT.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant that holds a class or nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
          @kept = Node.new(0)
          def self.kept = @kept
        end
        Keeper = nil if 1 < 0
        i = 0
        while i < 3
          i = i + 1
          earlier = Keeper.kept.rest
          Keeper.kept.rest = Node.new(i)
          show(earlier.value)
        end
        show(Keeper.kept.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with a constant that holds a class whose own constant holds nil" do
      let(:program_text) { <<~RUBY }
        class Keeper
          @kept = Node.new(0)
          def self.kept = @kept
        end
        KEEPER = Keeper
        Keeper = nil
        i = 0
        while i < 3
          i = i + 1
          earlier = KEEPER.kept.rest
          KEEPER.kept.rest = Node.new(i)
          show(earlier.value)
        end
        show(KEEPER.kept.rest.value)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end
  end
end

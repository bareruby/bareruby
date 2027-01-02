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
      class Integer
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a class defined in a class" do
      let(:program_text) { <<~RUBY }
        class Box
        end
        class Box::Inner
          K = 1
          def value = 2
        end
        show(Box::Inner::K)
        show(Box::Inner.new.value)
      RUBY

      it { is_expected.to eq("1\n2\n") }
    end

    context "with a module defined in a module" do
      let(:program_text) { <<~RUBY }
        module Box
        end
        module Box::Inner
          K = 1
        end
        show(Box::Inner::K)
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with a class defined in Object" do
      let(:program_text) { <<~RUBY }
        class Object::Inner
          K = 1
        end
        show(Inner::K)
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with classes of the same name defined in two classes and at the top level" do
      let(:program_text) { <<~RUBY }
        class Box
        end
        class Case
        end
        class Box::Inner
          K = 1
        end
        class Case::Inner
          K = 2
        end
        class Inner
          K = 3
        end
        show(Box::Inner::K)
        show(Case::Inner::K)
        show(Inner::K)
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a class whose path goes through the superclass that has the class before it" do
      let(:program_text) { <<~RUBY }
        class Base
          class Box
          end
        end
        class Derived < Base
        end
        class Derived::Box::Inner
          K = 1
        end
        show(Base::Box::Inner::K)
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with a class whose path starts at a class of a singleton class" do
      let(:program_text) { <<~RUBY }
        class Box
          class << self
            class Case
            end
            class Case::Inner
              K = 1
            end
            def value = Case::Inner::K
          end
        end
        show(Box.value)
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with an assignment of nil to the constant that a branch never runs" do
      let(:program_text) { <<~RUBY }
        class Box
        end
        class Box::Inner
          K = 1
        end
        Box::Inner = nil if 2 < 1
        show(Box::Inner::K)
      RUBY

      it { is_expected.to eq("1\n") }
    end

    context "with a constant at the top level that has the name of a class defined with a path in a branch" do
      let(:program_text) { <<~RUBY }
        class Box
        end
        if 1 < 2
          class Box::Inner
          end
        end
        Inner = 3
        show(Inner)
      RUBY

      it { is_expected.to eq("3\n") }
    end

    context "with a constant at the top level that has the name of a class defined without a path in a branch" do
      let(:program_text) { <<~RUBY }
        if 1 < 2
          class Foo
          end
        end
        Foo = 3
        show(Foo)
      RUBY

      it { is_expected.to eq("3\n") }
    end
  end
end

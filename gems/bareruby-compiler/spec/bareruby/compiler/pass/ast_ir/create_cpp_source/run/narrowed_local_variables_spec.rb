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
        def ! = self ? false : true
      end
      module Kernel
        def nil? = false
      end
      class Object < BasicObject
        include Kernel
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class NilClass
        def nil? = true
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      def pick(chosen, value) = chosen ? value : nil
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that adds to its parameter that may be nil in the truthy side of an if that reads it" do
      let(:program_text) { <<~RUBY }
        def next_of(a)
          if a
            a + 1
          else
            0
          end
        end
        show(next_of(pick(true, 4)))
        show(next_of(pick(false, 4)))
      RUBY

      it { is_expected.to eq("5\n0\n") }
    end

    context "with a while that takes its next value in its condition until the value is nil" do
      let(:program_text) { <<~RUBY }
        def following(n) = n < 3 ? n + 1 : nil
        a = 0
        while (a = following(a))
          show(a)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with additions to variables that may be nil after an or-assignment, a call of nil?, a ! and an &&" do
      let(:program_text) { <<~RUBY }
        a = pick(false, 1)
        a ||= 7
        show(a + 1)
        b = pick(true, 2)
        show(b.nil? ? 0 : b + 1)
        c = pick(false, 3)
        show(!c ? 0 : c + 1)
        d = pick(true, 4)
        show((d && d + 1) || 0)
      RUBY

      it { is_expected.to eq("8\n3\n0\n5\n") }
    end
  end
end

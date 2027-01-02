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
      class NilClass
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an expanded and an unexpanded call whose blocks break through one ensure clause" do
      let(:program_text) { <<~RUBY }
        def held(&block) = block.call(3)
        def closing(number)
          yield number
        ensure
          held { |y| show(y + number + 30) }
        end
        def pass(&block) = closing(9, &block)
        closing(2) do |x|
          show(x)
          break if x < 3
        end
        pass do |x|
          show(x)
          break if x < 10
          show(5)
        end
        closing(4) { |x| show(x) }
      RUBY

      it { is_expected.to eq("2\n35\n9\n42\n4\n37\n") }
    end

    context "with expanded breaks in an ensure clause that the expansion of another call copies" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          yield number
        ensure
          show(number + 30)
        end
        def outer(number)
          begin
            show(number)
          ensure
            yield number
          end
        ensure
          closing(number + 5) { break }
        end
        def pass(&block) = closing(9, &block)
        outer(1) do |x|
          outer(x + 1) { break }
          show(x + 20)
        end
        pass { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n2\n37\n21\n36\n9\n39\n") }
    end
  end
end

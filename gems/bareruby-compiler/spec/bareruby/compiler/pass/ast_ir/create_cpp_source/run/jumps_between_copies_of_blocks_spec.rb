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
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      def twice(number)
        yield number
        yield number + 10
        0
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with a break through an ensure clause to another copy of the block" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              visit(x + 1, depth + 1) do |y|
                begin
                  yield y
                ensure
                  show(y + 30)
                end
                break if 12 < y
                1
              end
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n3\n33\n33\n13\n43\n43\n12\n42\n13\n43\n43\n") }
    end

    context "with a break with a value through an ensure clause to another copy of the block" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              value = visit(x + 1, depth + 1) do |y|
                begin
                  yield y
                ensure
                  show(y + 30)
                end
                break y + 80 if 12 < y
                1
              end
              show(value)
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n3\n33\n33\n3\n13\n43\n43\n93\n12\n42\n13\n43\n43\n93\n") }
    end

    context "with a return through two ensure clauses to another copy of the lambda" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              finish = ->(z) do
                begin
                  visit(z + 1, depth + 1) do |y|
                    begin
                      yield y
                    ensure
                      show(y + 30)
                    end
                    return y + 80 if 12 < y
                    1
                  end
                ensure
                  show(z + 60)
                end
                3
              end
              show(finish.call(x))
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n3\n33\n33\n62\n3\n13\n43\n43\n72\n61\n93\n12\n42\n13\n43\n43\n72\n71\n93\n") }
    end

    context "with a break through two ensure clauses to another copy of the block" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              visit(x + 1, depth + 1) do |y|
                begin
                  begin
                    yield y
                  ensure
                    show(y + 30)
                  end
                ensure
                  show(y + 60)
                end
                break if 12 < y
                1
              end
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n62\n3\n33\n63\n33\n63\n13\n43\n73\n43\n73\n12\n42\n72\n13\n43\n73\n43\n73\n") }
    end

    context "with a break through an ensure clause that yields to another copy of the block" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              visit(x + 1, depth + 1) do |y|
                begin
                  yield y
                ensure
                  yield y + 30
                end
                break if 12 < y
                1
              end
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n3\n33\n33\n63\n12\n42\n13\n43\n43\n73\n") }
    end

    context "with a break through an ensure clause with an expanded call to another copy of the block" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |x|
              visit(x + 1, depth + 1) do |y|
                begin
                  yield y
                ensure
                  twice(y) { |z| show(z + 30) }
                end
                break if 12 < y
                1
              end
              1
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n42\n3\n33\n43\n33\n43\n13\n43\n53\n43\n53\n12\n42\n52\n13\n43\n53\n43\n53\n") }
    end

    context "with a break to another copy of a block that two nested expansions copy" do
      let(:program_text) { <<~RUBY }
        def visit(number, depth)
          yield number
          if depth < 3
            twice(number) do |w|
              twice(w + 20) do |x|
                visit(x + 1, depth + 1) do |y|
                  begin
                    yield y
                  ensure
                    show(y + 30)
                  end
                  break if 42 < y
                  1
                end
                1
              end
            end
          end
          number
        end
        visit(1, 1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n22\n52\n43\n73\n73\n32\n62\n53\n83\n83\n32\n62\n53\n83\n83\n42\n72\n63\n93\n93\n") }
    end

    context "with a break to another copy of a block in a method that is not expanded" do
      let(:program_text) { <<~RUBY }
        class Item
          def initialize
            @value = 1
          end
          def visit(depth)
            yield @value
            if depth < 3
              twice(@value) do |x|
                @value = x + 1
                visit(depth + 1) do |y|
                  begin
                    yield y
                  ensure
                    show(y + 30)
                  end
                  break if 12 < y
                  1
                end
                1
              end
            end
            0
          end
        end
        Item.new.visit(1) { |x| show(x); 4 }
      RUBY

      it { is_expected.to eq("1\n2\n32\n3\n33\n33\n13\n43\n43\n12\n42\n13\n43\n43\n") }
    end
  end
end

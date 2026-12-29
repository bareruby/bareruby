# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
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
      # Calls of a method that uses an instance variable are not expanded.
      class Item
        def initialize
          @value = 3
        end
        def give
          yield @value
          0
        end
        def visit
          begin
            yield @value
          ensure
            show(9)
          end
          0
        end
      end
      def twice
        yield
        yield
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

    context "with a break through an ensure clause that passes a block that breaks" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              yield @value
            ensure
              visit { |x| show(x + 5); break }
            end
            0
          end
        end
        item = Item.new
        twice { item.finish { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("3\n8\n9\n3\n8\n9\n") }
    end

    context "with a break through an ensure clause that passes a block and calls a lambda" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              yield @value
            ensure
              give { |x| show(x + 5) }
              show(->(x) { x + 40 }.call(2))
            end
            0
          end
        end
        item = Item.new
        twice { item.finish { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("3\n8\n42\n3\n8\n42\n") }
    end

    context "with a break through an ensure clause that yields to a block that returns through another ensure clause" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              begin
                yield @value
              ensure
                show(10)
                yield 1
              end
            ensure
              show(20)
            end
            0
          end
        end
        def find(item)
          twice { item.finish { |x| show(x); break if x == 3; return 8 } }
          6
        end
        show(find(Item.new))
      RUBY

      it { is_expected.to eq("3\n10\n1\n20\n8\n") }
    end

    context "with a break through an ensure clause that raises through another ensure clause" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              begin
                yield @value
              ensure
                show(10)
                raise StandardError
              end
            ensure
              show(20)
            end
            0
          end
        end
        item = Item.new
        twice do
          item.finish { |x| show(x); break }
        rescue StandardError
          show(30)
        end
      RUBY

      it { is_expected.to eq("3\n10\n20\n30\n3\n10\n20\n30\n") }
    end

    context "with a break through an ensure clause with a variable that a block uses" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              yield @value
            ensure
              once(4) { |x| give { |y| show(x + y) } }
            end
            0
          end
          def once(number) = yield(number)
        end
        item = Item.new
        twice { item.finish { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("3\n7\n3\n7\n") }
    end
  end
end

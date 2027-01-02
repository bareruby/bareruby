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

    context "with a method that yields and passes a block that breaks" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit { |x| break }
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n9\n") }
    end

    context "with several calls of a method that passes a block that breaks" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit { |x| show(x); break }
          yield
        end
        def hand_on(&block) = run(Item.new, &block)
        run(Item.new) { show(1) }
        run(Item.new) { show(2) }
        hand_on { show(4) }
      RUBY

      it { is_expected.to eq("1\n3\n9\n1\n2\n3\n9\n2\n4\n3\n9\n4\n") }
    end

    context "with a method that uses the value of a break" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit { |x| break x + 1 }
        end
        show(run(Item.new) { show(1) })
        show(run(Item.new) { show(2) })
      RUBY

      it { is_expected.to eq("1\n9\n4\n2\n9\n4\n") }
    end

    context "with a method that passes a block that returns from a lambda" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          find = -> { item.visit { |x| return x + 1 }; 5 }
          show(find.call)
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n9\n4\n") }
    end

    context "with a method that passes a block that breaks in one run of a loop" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          number = 0
          while number < 3
            item.visit { |x| break if number == 1; show(x + number) }
            number = number + 1
          end
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n3\n9\n9\n5\n9\n") }
    end

    context "with a break that never runs" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit { |x| show(x); next; break }
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n3\n9\n") }
    end

    context "with a method that passes blocks in a block" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit { |x| item.visit { |y| show(y); break }; show(20); break }
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n3\n9\n20\n9\n") }
    end

    context "with a break through an ensure clause of the block and one of the called method" do
      let(:program_text) { <<~RUBY }
        def run(item)
          yield
          item.visit do |x|
            break if x == 3
          ensure
            show(8)
          end
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n8\n9\n") }
    end

    context "with a break through two ensure clauses" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              visit { |x| yield x }
            ensure
              show(10)
            end
            0
          end
        end
        def run(item)
          yield
          item.finish { |x| break }
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n9\n10\n") }
    end

    context "with a break in a rescue clause that has an ensure clause" do
      let(:program_text) { <<~RUBY }
        class Item
          def finish
            begin
              raise StandardError if @value == 3
            rescue StandardError
              yield @value
            ensure
              show(10)
            end
            0
          end
        end
        def run(item)
          yield
          item.finish { |x| break }
        end
        run(Item.new) { show(1) }
      RUBY

      it { is_expected.to eq("1\n10\n") }
    end

    context "with a Symbol passed to a method that passes a block that breaks" do
      let(:program_text) { <<~RUBY }
        class Item
          def print = show(@value)
        end
        def run(item)
          yield item
          item.visit { |x| break }
        end
        run(Item.new, &:print)
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end
  end
end

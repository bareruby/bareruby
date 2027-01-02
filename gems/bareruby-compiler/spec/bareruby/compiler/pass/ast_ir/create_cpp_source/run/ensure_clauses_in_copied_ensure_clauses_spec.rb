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
        def finish(number)
          @value = number
          begin
            yield number
          ensure
            begin
              begin
                yield number + 1
              ensure
                yield number + 2
              end
            ensure
              show(30)
            end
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

    context "with a break through an ensure clause whose inner ensure clauses yield" do
      let(:program_text) { <<~RUBY }
        item = Item.new
        twice { item.finish(1) { |x| show(x + 100); break } }
      RUBY

      it { is_expected.to eq("101\n102\n103\n30\n101\n102\n103\n30\n") }
    end

    context "with a return of a lambda through an ensure clause whose inner ensure clauses yield" do
      let(:program_text) { <<~RUBY }
        item = Item.new
        twice { show(-> { item.finish(1) { |x| show(x); return x } }.call) }
      RUBY

      it { is_expected.to eq("1\n2\n3\n30\n3\n1\n2\n3\n30\n3\n") }
    end

    context "with nested blocks that break through an ensure clause whose inner ensure clauses yield" do
      let(:program_text) { <<~RUBY }
        item = Item.new
        twice { twice { item.finish(1) { |x| show(x); break } } }
      RUBY

      it { is_expected.to eq("1\n2\n3\n30\n1\n2\n3\n30\n1\n2\n3\n30\n1\n2\n3\n30\n") }
    end

    context "with a break through an ensure clause whose inner ensure clause raises" do
      let(:program_text) { <<~RUBY }
        item = Item.new
        twice do
          item.finish(1) { |x| show(x); break if x < 3; raise StandardError }
        rescue StandardError
          show(40)
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n30\n40\n1\n2\n3\n30\n40\n") }
    end

    context "with a break through an ensure clause with three inner ensure clauses" do
      let(:program_text) { <<~RUBY }
        class Item
          def close(number)
            @value = number
            begin
              yield number
            ensure
              begin
                begin
                  begin
                    yield number + 1
                  ensure
                    yield number + 2
                  end
                ensure
                  yield number + 3
                end
              ensure
                show(40)
              end
            end
            0
          end
        end
        item = Item.new
        twice { item.close(1) { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n40\n1\n2\n3\n4\n40\n") }
    end

    context "with a break through an ensure clause whose inner ensure clauses use variables in blocks" do
      let(:program_text) { <<~RUBY }
        class Item
          def give = yield(@value)
          def close(number)
            @value = number
            begin
              yield number
            ensure
              begin
                begin
                  yield number + 1
                ensure
                  inner = 50
                  give { |x| show(x + inner) }
                  yield number + 2
                end
              ensure
                outer = 60
                give { |x| show(x + outer) }
              end
            end
            0
          end
        end
        item = Item.new
        twice { item.close(1) { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("1\n2\n51\n3\n61\n1\n2\n51\n3\n61\n") }
    end

    context "with a break through an ensure clause of a rescue clause whose inner ensure clauses yield" do
      let(:program_text) { <<~RUBY }
        class Item
          def recover(number)
            @value = number
            begin
              raise StandardError
            rescue StandardError
              yield number
            ensure
              begin
                begin
                  yield number + 1
                ensure
                  yield number + 2
                end
              ensure
                show(30)
              end
            end
            0
          end
        end
        item = Item.new
        twice { item.recover(1) { |x| show(x); break } }
      RUBY

      it { is_expected.to eq("1\n2\n3\n30\n1\n2\n3\n30\n") }
    end

    context "with a break through an ensure clause in a loop whose inner ensure clauses yield" do
      let(:program_text) { <<~RUBY }
        class Item
          def each_round(number)
            @value = number
            round = 0
            while round < 2
              round = round + 1
              begin
                yield number
              ensure
                begin
                  begin
                    yield number + 1
                  ensure
                    yield number + 2
                  end
                ensure
                  show(round + 30)
                end
              end
              number = number + 10
            end
            0
          end
        end
        item = Item.new
        twice { item.each_round(1) { |x| show(x); next if x < 9; break } }
      RUBY

      it { is_expected.to eq("1\n2\n3\n31\n11\n12\n13\n32\n1\n2\n3\n31\n11\n12\n13\n32\n") }
    end
  end
end

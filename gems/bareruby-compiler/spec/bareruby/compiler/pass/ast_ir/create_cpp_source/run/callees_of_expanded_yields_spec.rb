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
      def once(number) = yield(number)
      def both(number)
        yield number
        yield number + 1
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

    context "with methods that call each other with blocks and one that yields in a block" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          descend(number + 1) { |x| yield x } if number < 4
        end
        def descend(number)
          climb(number + 1) { |x| show(x + 20) } if number < 4
          yield number
        end
        descend(1) { |x| show(x + 10) }
      RUBY

      it { is_expected.to eq("23\n11\n") }
    end

    context "with a method that yields in a block within a block and uses the value of the yield" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          descend(number + 1) { |x| x + 7 } if number < 5
        end
        def descend(number)
          once(number + 1) { |x| climb(x + 1) { |y| yield y } if x < 9 } if number < 9
          show(yield(number))
        end
        climb(0) { |x| show(x + 100); x }
      RUBY

      it { is_expected.to eq("100\n11\n8\n") }
    end

    context "with a method that passes a block that yields to itself from an expanded block" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          both(number) { |x| climb(x + 1) { |y| yield y; show(x + 100) } } if number < 3
        end
        climb(1) { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n101\n102\n4\n101\n103\n3\n102\n") }
    end

    context "with several calls of a method that passes a block that yields to itself from an expanded block" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          both(number) { |x| climb(x + 1) { |y| yield y; show(x + 100) } } if number < 3
        end
        climb(1) { |x| show(x) }
        climb(2) { |x| show(x + 10) }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n101\n102\n4\n101\n103\n3\n102\n12\n13\n102\n14\n103\n") }
    end

    context "with a method that calls super and passes a block that yields to itself from an expanded block" do
      let(:program_text) { <<~RUBY }
        class Base
          def climb(number) = yield(number)
        end
        class Leaf < Base
          def climb(number)
            super(number) { |x| yield x }
            both(number) { |x| climb(x + 1) { |y| yield y; show(x + 100) } } if number < 3
          end
        end
        Leaf.new.climb(1) { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n101\n102\n4\n101\n103\n3\n102\n") }
    end

    context "with a method that passes a block that rescues an exception of its yield to itself" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          if number < 3
            both(number) do |x|
              climb(x + 1) do |y|
                yield y
              rescue StandardError
                show(9)
              ensure
                show(x + 100)
              end
            end
          end
        end
        climb(1) { |x| show(x); raise StandardError if x == 3 }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n9\n101\n102\n4\n101\n103\n3\n9\n102\n") }
    end

    context "with a method that passes a block with a next and a break after its yield to itself" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          if number < 3
            both(number) { |x| climb(x + 1) { |y| yield y; next if y == 3; show(x + 100); break if x == 3 } }
          end
          0
        end
        climb(1) { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n4\n101\n103\n3\n") }
    end

    context "with a method that passes a block that yields to itself in a lambda" do
      let(:program_text) { <<~RUBY }
        def climb(number)
          yield number
          both(number) { |x| ->(z) { climb(z + 1) { |y| yield y; show(z + 100) } }.call(x) } if number < 3
        end
        climb(1) { |x| show(x) }
      RUBY

      it { is_expected.to eq("1\n2\n101\n3\n101\n102\n4\n101\n103\n3\n102\n") }
    end
  end
end

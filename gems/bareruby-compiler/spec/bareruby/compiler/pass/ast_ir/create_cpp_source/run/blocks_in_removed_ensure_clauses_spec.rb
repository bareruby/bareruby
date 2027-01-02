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
        Primitive.native_def :>, function: :more, returns: Bool, parameters: { self: Int, other: Int }
        def double = self + self
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Problem < StandardError
      end
      def once = yield
      def twice
        yield 1
        yield 2
      end
      def held(&block) = block.call(5)
      def change(number, &block) = block.call(number)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::more(int32_t value, int32_t other) { return value > other; }
    CPP

    context "with a block in an ensure clause that the breaks of two blocks go through" do
      let(:program_text) { <<~RUBY }
        def closing
          yield
        ensure
          held { |number| show(number) }
        end
        show(closing { break 1 })
        show(closing { break 2 })
      RUBY

      it { is_expected.to eq("5\n1\n5\n2\n") }
    end

    context "with a lambda in an ensure clause that the breaks of two blocks go through" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          yield
        ensure
          show(-> { number + 10 }.call)
        end
        show(closing(1) { break 3 })
        show(closing(2) { break 4 })
      RUBY

      it { is_expected.to eq("11\n3\n12\n4\n") }
    end

    context "with a symbol block argument in an ensure clause that the breaks of two blocks go through" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          yield
        ensure
          show(change(number, &:double))
        end
        show(closing(1) { break 3 })
        show(closing(2) { break 4 })
      RUBY

      it { is_expected.to eq("2\n3\n4\n4\n") }
    end

    context "with a block in the default value of a block parameter in an ensure clause" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          yield
        ensure
          once { |value = held { |given| given + number }| show(value) }
        end
        show(closing(1) { break 3 })
        show(closing(2) { break 4 })
      RUBY

      it { is_expected.to eq("6\n3\n7\n4\n") }
    end

    context "with nested blocks in an ensure clause inside an ensure clause" do
      let(:program_text) { <<~RUBY }
        def closing
          yield
        ensure
          begin
            held { |number| held { |other| show(number + other) } }
          ensure
            held { |number| show(number) }
          end
        end
        show(closing { break 1 })
        show(closing { break 2 })
      RUBY

      it { is_expected.to eq("10\n5\n1\n10\n5\n2\n") }
    end

    context "with an ensure clause whose block passes a block in each of its two runs" do
      let(:program_text) { <<~RUBY }
        def closing
          yield
        ensure
          twice { |number| held { |other| show(number + other) } }
        end
        twice { |number| closing { break if number < 2; show(20) } }
        show(closing { break 3 })
      RUBY

      it { is_expected.to eq("6\n7\n20\n6\n7\n6\n7\n3\n") }
    end

    context "with blocks that leave an ensure clause that passes a block by next, break, return and raise" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          yield number
        ensure
          held { |other| show(number + other) }
        end
        def leave(number)
          closing(number) { |value| next 1 if value < 2; show(20) }
          closing(number + 10) { |value| break 2 if value < 12; show(21) }
          closing(number + 20) { |value| return 3 if value < 22; show(22) }
          closing(number + 30) { |value| raise Problem if value < 33; show(23) }
          4
        end
        show(leave(1))
        begin
          leave(2)
        rescue Problem
          show(30)
        end
      RUBY

      it { is_expected.to eq("6\n16\n26\n3\n20\n7\n21\n17\n22\n27\n37\n30\n") }
    end

    context "with an ensure clause that calls its method again with a block" do
      let(:program_text) { <<~RUBY }
        def visit(number)
          begin
            yield number
          ensure
            visit(number + 1) { |value| show(value + 100) } if number < 2
          end
        end
        visit(1) { |number| show(number); break }
        visit(1) { |number| show(number + 10); break if number > 1 }
      RUBY

      it { is_expected.to eq("1\n102\n11\n102\n") }
    end

    context "with a block that passes a block and breaks through ensure clauses that yield" do
      let(:program_text) { <<~RUBY }
        def closing(number)
          begin
            begin
              yield number
            ensure
              yield 1
            end
          ensure
            yield 2
          end
        end
        closing(3) { |number| show(number); once { show(6) }; break }
        closing(4) { |number| show(number); break }
      RUBY

      it { is_expected.to eq("3\n6\n1\n6\n2\n6\n4\n1\n2\n") }
    end
  end
end

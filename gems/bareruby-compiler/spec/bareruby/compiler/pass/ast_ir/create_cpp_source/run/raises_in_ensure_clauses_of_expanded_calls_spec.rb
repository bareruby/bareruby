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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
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
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Boom < StandardError
      end
      class Goer
        def go = 3
      end
      def goer(number)
        Goer.new if number < 1
      end
      def boom = Primitive.raise_exception(Boom)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with an inner ensure clause that calls a method that raises and two expanded calls whose blocks return" do
      let(:program_text) { <<~RUBY }
        def held(number)
          begin
            yield number
          ensure
            boom if 0 < number
          end
        ensure
          show(number + 100)
        end
        def first(number)
          held(number) { return 5 if number < 1 }
          6
        rescue Boom
          7
        end
        def second(number)
          held(number) { return 8 if number < 1 }
          9
        rescue Boom
          10
        end
        show(first(0))
        show(first(1))
        show(second(0))
        show(second(1))
      RUBY

      it { is_expected.to eq("100\n5\n101\n7\n100\n8\n101\n10\n") }
    end

    context "with an inner ensure clause that calls a method of nil and two expanded calls whose blocks return" do
      let(:program_text) { <<~RUBY }
        def held(number)
          begin
            yield number
          ensure
            goer(number).go
          end
        ensure
          show(number + 100)
        end
        def first(number)
          held(number) { return 5 if number < 1 }
          6
        rescue NoMethodError
          7
        end
        def second(number)
          held(number) { return 8 if number < 1 }
          9
        rescue NoMethodError
          10
        end
        show(first(0))
        show(first(1))
        show(second(0))
        show(second(1))
      RUBY

      it { is_expected.to eq("100\n5\n101\n7\n100\n8\n101\n10\n") }
    end

    context "with an inner ensure clause and another branch that raise and two expanded calls whose blocks return" do
      let(:program_text) { <<~RUBY }
        def held(number)
          if number < 2
            begin
              yield number
            ensure
              boom if 0 < number
            end
          else
            boom
          end
        ensure
          show(number + 100)
        end
        def first(number)
          held(number) { return 5 }
        rescue Boom
          7
        end
        def second(number)
          held(number) { return 8 }
        rescue Boom
          9
        end
        show(first(0))
        show(first(2))
        show(second(0))
        show(second(2))
      RUBY

      it { is_expected.to eq("100\n5\n102\n7\n100\n8\n102\n9\n") }
    end

    context "with an inner ensure clause that raises, an expanded call in a lambda and one in a method" do
      let(:program_text) { <<~RUBY }
        def held(number)
          begin
            yield number
          ensure
            boom if 0 < number
          end
        ensure
          show(number + 100)
        end
        def first(number)
          run = lambda do |value|
            held(value) { return 5 if value < 1 }
            6
          end
          run.call(number)
        rescue Boom
          7
        end
        def second(number)
          held(number) { return 8 if number < 1 }
          9
        rescue Boom
          10
        end
        show(first(0))
        show(first(1))
        show(second(0))
        show(second(1))
      RUBY

      it { is_expected.to eq("100\n5\n101\n7\n100\n8\n101\n10\n") }
    end

    context "with an ensure clause in a rescue clause that raises the handled exception again" do
      let(:program_text) { <<~RUBY }
        def held(number)
          begin
            boom if 0 < number
          rescue Boom => e
            begin
              yield 0
            ensure
              Primitive.raise_exception(e)
            end
          end
        ensure
          show(number + 100)
        end
        def first(number)
          held(number) { |x| break if x < 1 }
          6
        rescue Boom
          7
        end
        def second(number)
          held(number) { |x| break if x < 1 }
          9
        rescue Boom
          10
        end
        show(first(0))
        show(first(1))
        show(second(0))
        show(second(1))
      RUBY

      it { is_expected.to eq("100\n6\n101\n7\n100\n9\n101\n10\n") }
    end

    context "with an inner ensure clause that raises, an unexpanded call and an expanded one whose blocks return" do
      let(:program_text) { <<~RUBY }
        def held(number)
          begin
            yield number
          ensure
            boom if 0 < number
          end
        ensure
          show(number + 100)
        end
        def pass(number, &block) = held(number, &block)
        def first(number)
          pass(number) { return 5 if number < 1 }
          6
        rescue Boom
          7
        end
        def second(number)
          held(number) { return 8 if number < 1 }
          9
        rescue Boom
          10
        end
        show(first(0))
        show(first(1))
        show(second(0))
        show(second(1))
      RUBY

      it { is_expected.to eq("100\n5\n101\n7\n100\n8\n101\n10\n") }
    end
  end
end

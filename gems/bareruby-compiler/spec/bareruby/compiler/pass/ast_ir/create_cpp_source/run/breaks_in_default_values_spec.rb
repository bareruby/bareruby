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
        Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Boom < StandardError
      end
      def boom = Primitive.raise_exception(Boom)
      def once
        value = yield
        show(9)
        value
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with a block that some calls give no argument" do
      let(:program_text) { <<~RUBY }
        def give(number) = yield(number)
        def run(k)
          show(once { |a = (break 5 if k < 2; 3)| a + 1 })
          show(give(2) { |a = (break 5 if k < 2; 3)| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n3\n9\n4\n3\n") }
    end

    context "with a keyword parameter" do
      let(:program_text) { <<~RUBY }
        def run(k)
          show(once { |a: (break 5 if k < 2; 3)| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n9\n4\n") }
    end

    context "with a default value that reads an earlier parameter" do
      let(:program_text) { <<~RUBY }
        def give(number) = yield(number)
        def run(k)
          show(give(k) { |a, b = (break a + 5 if a < 2; a + 1)| a + b })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("6\n5\n") }
    end

    context "with a method that calls its block with call" do
      let(:program_text) { <<~RUBY }
        def keep(&block)
          value = block.call
          show(8)
          value
        end
        def run(k)
          show(keep { |a = (break 5 if k < 2; 3)| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n8\n4\n") }
    end

    context "with a method that uses an instance variable" do
      let(:program_text) { <<~RUBY }
        class Item
          def initialize
            @value = 7
          end
          def visit
            value = yield
            show(@value)
            value
          end
        end
        def run(k)
          show(Item.new.visit { |a = (break 5 if k < 2; 3)| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n7\n4\n") }
    end

    context "with a block given to lambda" do
      let(:program_text) { <<~RUBY }
        def run(k)
          f = lambda { |a = (break 5 if k < 2; 3)| a + 1 }
          show(f.call)
          show(f.call(6))
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n7\n4\n7\n") }
    end

    context "with a lambda literal" do
      let(:program_text) { <<~RUBY }
        def run(k)
          f = ->(a = (break 5 if k < 2; 3), b: (break 6 if k < 3; 4)) { a + b }
          show(f.call)
          show(f.call(7, b: 1))
        end
        run(1)
        run(2)
        run(3)
      RUBY

      it { is_expected.to eq("5\n8\n6\n8\n7\n8\n") }
    end

    context "with a lambda literal in a loop" do
      let(:program_text) { <<~RUBY }
        number = 0
        while number < 3
          number = number + 1
          show(->(a = (break 5 if number < 2; 3)) { a + number }.call)
        end
        show(number)
      RUBY

      it { is_expected.to eq("5\n5\n6\n3\n") }
    end

    context "with a lambda literal that a method returns" do
      let(:program_text) { <<~RUBY }
        def make(k) = ->(a = (break 5 if k < 2; 3)) { a + 1 }
        show(make(1).call)
        show(make(2).call)
      RUBY

      it { is_expected.to eq("5\n4\n") }
    end

    context "with a lambda literal that returns nil" do
      let(:program_text) { <<~RUBY }
        def run(k)
          f = ->(a = (break 5 if k < 2; 3)) { nil }
          show(f.call || 0)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n0\n") }
    end

    context "with a return in the default value of a lambda literal at the top level" do
      let(:program_text) { <<~RUBY }
        number = 1
        f = ->(a = (return 5 if number < 2; 3)) { a + 1 }
        show(f.call)
        number = 2
        show(f.call)
      RUBY

      it { is_expected.to eq("5\n4\n") }
    end

    context "with a block in a loop" do
      let(:program_text) { <<~RUBY }
        number = 0
        while number < 3
          number = number + 1
          show(once { |a = (break 5 if number < 2; 3)| a + number })
        end
        show(number)
      RUBY

      it { is_expected.to eq("5\n9\n5\n9\n6\n3\n") }
    end

    context "with a block in a block" do
      let(:program_text) { <<~RUBY }
        def run(k)
          show(once { show(once { |a = (break 5 if k < 2; 3)| a + 1 }); 2 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n9\n2\n9\n4\n9\n2\n") }
    end

    context "with a loop that breaks in the default value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          number = 0
          show(once { |a = (while number < 5; number = number + 1; break if number == 3; end; break number if k < 2; 4)| a })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("3\n9\n4\n") }
    end

    context "with an ensure clause in the default value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          show(once { |a = begin; break 5 if k < 2; 3; ensure; show(8); end| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("8\n5\n8\n9\n4\n") }
    end

    context "with a break that gives an instance" do
      let(:program_text) { <<~RUBY }
        class Item
          def initialize(value)
            @value = value
          end
          def value = @value
        end
        def make(k) = once { |a = (break Item.new(k) if k < 2; 3)| Item.new(a + 1) }
        broken = make(1)
        given = make(2)
        show(broken.value)
        show(given.value)
      RUBY

      it { is_expected.to eq("9\n1\n4\n") }
    end

    context "with a method that calls itself with the block" do
      let(:program_text) { <<~RUBY }
        def visit(number)
          show(yield)
          show(visit(number + 1) { |a = (break 5 if number == 1; 3)| a + number }) if number < 2
          number
        end
        visit(0) { 7 }
      RUBY

      it { is_expected.to eq("7\n3\n5\n1\n") }
    end

    context "with a break that gives no value" do
      let(:program_text) { <<~RUBY }
        def run(k)
          show(once { |a = (break if k < 2; 3)| a } || 0)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("0\n9\n3\n") }
    end

    context "with a block that returns nil" do
      let(:program_text) { <<~RUBY }
        def run(k)
          show(once { |a = (break 5 if k < 2; 3)| nil } || 0)
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n9\n0\n") }
    end

    context "with a method that has an ensure clause" do
      let(:program_text) { <<~RUBY }
        def closed
          yield
        ensure
          show(7)
        end
        def run(k)
          show(closed { |a = (break 5 if k < 2; 3)| a + 1 })
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("7\n5\n7\n4\n") }
    end

    context "with a block in a block inside a begin with an ensure clause" do
      let(:program_text) { <<~RUBY }
        def run(k)
          begin
            once { show(once { |a = (break 5 if k < 2; 3)| a + 1 }); 2 }
          ensure
            show(7)
          end
        end
        show(run(1))
        show(run(2))
      RUBY

      it { is_expected.to eq("5\n9\n7\n2\n9\n4\n9\n7\n2\n") }
    end

    context "with a method that rescues an exception of the default value" do
      let(:program_text) { <<~RUBY }
        def safe
          yield
        rescue Boom
          show(7)
          2
        end
        def run(k)
          show(safe { |a = (break 5 if k < 2; boom if k < 3; 3)| a + 1 })
        end
        run(1)
        run(2)
        run(3)
      RUBY

      it { is_expected.to eq("5\n7\n2\n4\n") }
    end

    context "with a block that is called again after its method ends" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def initialize
            @block = nil
          end
          def keep(&block)
            @block = block
            block.call
          end
          def again = @block ? @block.call : 0
        end
        def run(k)
          keeper = Keeper.new
          show(keeper.keep { |a = (break 5 if k < 2; 3)| a + 1 })
          begin
            show(keeper.again)
          rescue LocalJumpError
            show(8)
          end
        end
        run(1)
        run(2)
      RUBY

      it { is_expected.to eq("5\n8\n4\n4\n") }
    end
  end
end

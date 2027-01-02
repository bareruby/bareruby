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
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      class Bang < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def seven
        show(7)
        7
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with operators on the value of an operator whose receiver or argument raises" do
      let(:program_text) { <<~RUBY }
        begin
          show(boom + 1 + 2)
        rescue Boom
          show(2)
        end
        begin
          show(1 + boom + 2)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with operators on the values of methods whose arguments raise" do
      let(:program_text) { <<~RUBY }
        def add(a, k: 1) = a + k
        begin
          show(add(boom) + 1)
        rescue Boom
          show(2)
        end
        begin
          show(add(1, k: boom) + 1)
        rescue Boom
          show(3)
        end
        show(add(2, k: 3) + 1)
      RUBY

      it { is_expected.to eq("2\n3\n6\n") }
    end

    context "with operators on an operator on the value of a method that returns its argument" do
      let(:program_text) { <<~RUBY }
        def itself_of(x) = x
        begin
          show(itself_of(boom) + 1 + 2)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a call on an object that new makes from an argument that raises" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(a)
            @a = a + 1
          end
          def a = @a
        end
        begin
          show(Holder.new(boom).a + 1)
        rescue Boom
          show(2)
        end
        show(Holder.new(2).a + 1)
      RUBY

      it { is_expected.to eq("2\n4\n") }
    end

    context "with an operator on the value of super whose argument raises" do
      let(:program_text) { <<~RUBY }
        class Base
          def add(a) = a + 1
        end
        class Derived < Base
          def add(a) = super(a < 1 ? boom : a) + 1
        end
        class Stopped < Base
          def add(a) = super(boom) + 1
        end
        begin
          show(Stopped.new.add(1) + 1)
        rescue Boom
          show(2)
        end
        show(Derived.new.add(3))
      RUBY

      it { is_expected.to eq("2\n5\n") }
    end

    context "with an operator on the value of a yield whose argument raises" do
      let(:program_text) { <<~RUBY }
        def give = yield(boom) + 1
        begin
          show(give { |x| x + 1 } + 1)
        rescue Boom
          show(2)
        end
        begin
          show(give { |x| x } + 1)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with an operator on the value of a Proc whose argument raises" do
      let(:program_text) { <<~RUBY }
        def give(&b) = b.call(boom) + 1
        begin
          show(give { |x| x + 1 } + 1)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with an operator on the value of an attribute assignment to a receiver that raises" do
      let(:program_text) { <<~RUBY }
        begin
          show((boom.size = 5) + 1)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with methods and a lambda that return a value that raises" do
      let(:program_text) { <<~RUBY }
        def direct
          return boom
        end
        def assigned
          value = boom
          return value
        end
        begin
          show(direct + 1)
        rescue Boom
          show(2)
        end
        begin
          show(assigned + 1)
        rescue Boom
          show(3)
        end
        begin
          returning = -> { return boom }
          show(returning.call + 1)
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("2\n3\n4\n") }
    end

    context "with a return of another type after a statement that raises" do
      let(:program_text) { <<~RUBY }
        def stopped
          boom
          return 1.5
        end
        def pick(n) = n < 1 ? stopped : 5
        show(pick(1))
        begin
          show(pick(0))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a method that only calls itself besides an argument that raises" do
      let(:program_text) { <<~RUBY }
        def endless(n) = endless(n)
        begin
          show(boom)
        rescue Boom
          show(2)
        end
        show(endless(1))
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:34: cannot determine the return type of 'endless'") }
    end
  end
end

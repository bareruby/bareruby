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

    context "with a call that leaves out the only parameter" do
      let(:program_text) { <<~RUBY }
        def raiser(a = Primitive.raise_exception(Boom))
          show(a)
        end
        begin
          raiser
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with calls that pass the parameter before and after a call that leaves it out" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = a + 1
        show(raiser(3))
        begin
          show(raiser)
        rescue Boom
          show(2)
        end
        show(raiser(4))
      RUBY

      it { is_expected.to eq("4\n2\n5\n") }
    end

    context "with a keyword parameter whose default value raises between two that do not" do
      let(:program_text) { <<~RUBY }
        def raiser(a = 1, k: boom, j: seven) = a + k + j
        begin
          show(raiser)
        rescue Boom
          show(2)
        end
        show(raiser(k: 3))
      RUBY

      it { is_expected.to eq("2\n7\n11\n") }
    end

    context "with a default value that runs before the one that raises" do
      let(:program_text) { <<~RUBY }
        def raiser(a = seven, b = boom) = a + b
        begin
          show(raiser)
        rescue Boom
          show(2)
        end
        show(raiser(1, 2))
      RUBY

      it { is_expected.to eq("7\n2\n3\n") }
    end

    context "with a default value that uses the parameter whose default value raises" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom, b = a + 1) = b + 1
        begin
          show(raiser)
        rescue Boom
          show(2)
        end
        show(raiser(1))
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with a default value that calls a method whose default value raises" do
      let(:program_text) { <<~RUBY }
        def inner(a = boom) = a + 1
        def raiser(a = inner) = a + 1
        begin
          show(raiser)
        rescue Boom
          show(2)
        end
        show(raiser(inner(3)))
      RUBY

      it { is_expected.to eq("2\n5\n") }
    end

    context "with a parameter of initialize and of the initialize that super calls" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(a = boom)
            @a = a + 1
          end
          def a = @a
        end
        class Derived < Base
          def initialize(b)
            super() if b < 1
            super(b)
          end
        end
        begin
          Base.new
        rescue Boom
          show(2)
        end
        begin
          Derived.new(0)
        rescue Boom
          show(3)
        end
        show(Derived.new(4).a)
      RUBY

      it { is_expected.to eq("2\n3\n5\n") }
    end

    context "with a break that gives the call of new an object after the default value of initialize raises" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(a = boom)
            @a = yield(a)
          end
          def a = @a
        end
        begin
          holder = Holder.new { |x| break Holder.new(3) { |y| y } }
          show(holder.a)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a parameter that super passes on" do
      let(:program_text) { <<~RUBY }
        class Base
          def add(a) = a + 1
        end
        class Derived < Base
          def add(a = boom) = super
        end
        begin
          show(Derived.new.add)
        rescue Boom
          show(2)
        end
        show(Derived.new.add(3))
      RUBY

      it { is_expected.to eq("2\n4\n") }
    end

    context "with a method that calls the block it is given" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom, &b) = b.call(a)
        begin
          show(raiser { |x| x + 1 })
        rescue Boom
          show(2)
        end
        show(raiser(3) { |x| x + 1 })
      RUBY

      it { is_expected.to eq("2\n4\n") }
    end

    context "with ensure and rescue clauses in the body and in the method that calls it" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom)
          a + 1
        rescue Boom
          show(8)
          8
        ensure
          show(9)
        end
        def caller_of_raiser
          raiser
        ensure
          show(6)
        end
        begin
          show(caller_of_raiser)
        rescue Boom
          show(2)
        end
        show(raiser(3))
      RUBY

      it { is_expected.to eq("6\n2\n9\n4\n") }
    end

    context "with a body that calls its own method without the parameter" do
      let(:program_text) { <<~RUBY }
        def raiser(n, a = boom)
          return a + 1 if n < 1
          raiser(0) + a
        end
        show(raiser(0, 3))
        begin
          show(raiser(1, 3))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n2\n") }
    end

    context "with a call of an undefined method after the call that raises" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 5
        begin
          raiser
          missing
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a body whose value has another type than the other side of a condition" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 1.5
        def pick(n) = n < 1 ? raiser : 5
        show(pick(1))
        begin
          show(pick(0))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with break and return of another type in blocks that the body never calls" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = yield(a)
        def pick(n)
          return raiser { |x| break 1.5 } if n < 1
          raiser { |x| return 2.5 } if n < 2
          n
        end
        show(pick(2))
        begin
          show(pick(1))
        rescue Boom
          show(3)
        end
        begin
          show(pick(0))
        rescue Boom
          show(4)
        end
      RUBY

      it { is_expected.to eq("2\n3\n4\n") }
    end

    context "with a rescue clause of another type for an exception that the body raises" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = Primitive.raise_exception(Bang)
        value = begin
          raiser
        rescue Bang
          1.5
        rescue Boom
          2
        end
        show(value)
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a default value that always returns and a body whose value has another type" do
      let(:program_text) { <<~RUBY }
        def early(a = (nil || (return 1); 2)) = 1.5
        show(early + 1)
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with operators on the value of the call and a method that returns its argument" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 5
        def itself_of(x) = x
        begin
          show(raiser + 1 + 2)
        rescue Boom
          show(2)
        end
        begin
          show(itself_of(raiser) + 1 + 2)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with a yield that passes the value of the call to a block" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 5
        def give(n) = n < 1 ? yield(raiser) + 1 : yield(n) + 1
        begin
          show(give(0) { |x| x + 1 } + 1)
        rescue Boom
          show(2)
        end
        show(give(3) { |x| x + 1 } + 1)
      RUBY

      it { is_expected.to eq("2\n6\n") }
    end

    context "with a body that returns the parameter and a method that returns the value of the call" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom)
          return a
        end
        def caller_of_raiser
          value = raiser
          return value
        end
        begin
          show(raiser + 1)
        rescue Boom
          show(2)
        end
        begin
          show(caller_of_raiser + 1)
        rescue Boom
          show(3)
        end
        show(raiser(3) + 1)
      RUBY

      it { is_expected.to eq("2\n3\n4\n") }
    end

    context "with a body that returns another type than the other side of a condition" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom)
          return 1.5
        end
        def pick(n) = n < 1 ? raiser : 5
        show(pick(1))
        begin
          show(pick(0))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a next of another type after the call in a block" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 5
        def give = yield(1)
        begin
          show(give { |x| raiser; next 1.5 if x < 2; 3 } + 1)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with the call as the condition of a when" do
      let(:program_text) { <<~RUBY }
        class Integer
          def ===(other) = self < other
        end
        def raiser(a = boom) = 5
        begin
          case 4
          when raiser then show(1)
          else show(3)
          end
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a variable that only the call that raises assigns" do
      let(:program_text) { <<~RUBY }
        def raiser(a = boom) = 5
        begin
          value = raiser
        rescue Boom
          show(2)
        end
        value + 1
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:34: no definition of '+' accepts this call") }
    end
  end
end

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
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class Boom < Exception
      end
      class Bang < Exception
      end
      def boom = Primitive.raise_exception(Boom)
      def bang = Primitive.raise_exception(Bang)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
    CPP

    context "with a block that always raises beside a value of another type" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        def pick(n) = n < 1 ? fixed { boom } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a block that raises on one path" do
      let(:program_text) { <<~RUBY }
        def add(a = yield) = a + 1
        def pick(n) = add { n < 1 ? boom : 7 }
        show(pick(3))
        begin
          show(pick(0))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("8\n2\n") }
    end

    context "with calls that pass a block that raises, a block that returns a value and an argument" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield)
          show(a)
          1.5
        end
        def pick(n) = n < 1 ? fixed { boom } : 5
        fixed { 7 }
        fixed(6) { boom }
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("7\n6\n5\n2\n") }
    end

    context "with a keyword parameter after a parameter that has a value" do
      let(:program_text) { <<~RUBY }
        def fixed(n, a = n + 1, k: yield(a))
          show(k)
          1.5
        end
        def pick(n) = n < 1 ? fixed(n) { |x| boom } : 5
        fixed(1, k: 4) { |x| boom }
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n5\n2\n") }
    end

    context "with a default value that reads the parameter before it" do
      let(:program_text) { <<~RUBY }
        def add(a = yield, b = a + 1) = b + 1
        def fixed(a = yield, b = a + 1) = 1.5
        def pick(n) = n < 1 ? fixed { boom } : 5
        show(add { 3 })
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n5\n2\n") }
    end

    context "with a default value that raises after the yield and a body that returns another type" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield, b = boom)
          return 1.5
        end
        def pick(n) = n < 1 ? fixed { show(9) } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n9\n2\n") }
    end

    context "with a body that raises before a return of another type" do
      let(:program_text) { <<~RUBY }
        def fixed(n, a = yield)
          if n < 9
            boom
            return 1.5
          end
          a
        end
        def pick(n) = n < 1 ? fixed(n) { boom } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a yield in the body in place of the default value" do
      let(:program_text) { <<~RUBY }
        def fixed(n)
          a = yield
          if n < 9
            boom
            return 1.5
          end
          a
        end
        def pick(n) = n < 1 ? fixed(n) { boom } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with break and return in the blocks" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        def pick(n)
          return fixed { break 7 } if n < 1
          fixed { n < 2 ? (return 6) : boom } if n < 3
          n
        end
        show(pick(5))
        show(pick(0))
        show(pick(1))
        begin
          pick(2)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n7\n6\n2\n") }
    end

    context "with next in the block" do
      let(:program_text) { <<~RUBY }
        def add(a = yield) = a + 1
        def pick(n) = add { next 7 if n < 1; boom }
        show(pick(0))
        begin
          show(pick(3))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("8\n2\n") }
    end

    context "with initialize and the initialize that super calls" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(a = yield)
            @a = a
          end
          def a = @a
        end
        class Derived < Base
          def initialize(n)
            super() { n < 1 ? boom : n + 2 }
          end
        end
        def pick(n) = n < 1 ? Base.new { boom }.a : 5
        show(Base.new { 3 }.a)
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
        show(Derived.new(6).a)
        begin
          show(Derived.new(0).a)
        rescue Boom
          show(1)
        end
      RUBY

      it { is_expected.to eq("3\n5\n2\n8\n1\n") }
    end

    context "with super that passes the block to a method of the superclass" do
      let(:program_text) { <<~RUBY }
        class Base
          def fixed(a = yield) = 1.5
        end
        class Derived < Base
          def fixed = super
        end
        def pick(n) = n < 1 ? Derived.new.fixed { boom } : 5
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("5\n2\n") }
    end

    context "with a Proc that the default value calls" do
      let(:program_text) { <<~RUBY }
        class Holder
          def initialize(stored)
            @stored = stored
          end
          def fixed(a = @stored.call) = 1.5
        end
        def called(given, a = given.call) = 1.5
        def pick(n)
          return Holder.new(proc { boom }).fixed if n < 1
          called(-> { boom }) if n < 2
          n
        end
        show(pick(5))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
        begin
          pick(1)
        rescue Boom
          show(3)
        end
      RUBY

      it { is_expected.to eq("5\n2\n3\n") }
    end

    context "with a rescue clause, an ensure clause and a yield in the default value" do
      let(:program_text) { <<~RUBY }
        def rescued(a = begin; yield; rescue Boom; 4; end) = a
        def ensured(a = begin; yield; ensure; show(6); end) = 1.5
        def pick(n) = n < 1 ? ensured { boom } : 5
        show(rescued { boom })
        show(pick(3))
        begin
          pick(0)
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n5\n6\n2\n") }
    end

    context "with the call in an argument, an assignment and a method with rescue and ensure clauses" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        def itself_of(x) = 5
        def assigned(n)
          value = n
          value = fixed { boom } if n < 1
          value
        end
        def rescued(n)
          n < 1 ? fixed { boom } : 5
        rescue Boom
          4
        ensure
          show(6)
        end
        begin
          show(itself_of(fixed { boom }))
        rescue Boom
          show(2)
        end
        begin
          show(assigned(0))
        rescue Boom
          show(3)
        end
        show(rescued(0))
      RUBY

      it { is_expected.to eq("2\n3\n6\n4\n") }
    end

    context "with a block that calls the method around it" do
      let(:program_text) { <<~RUBY }
        def add(n, a = (n < 1 ? yield : add(n - 1) { yield })) = a + 1
        def repeated(n, a = (n < 1 ? boom : yield)) = 7
        def around(n) = repeated(n) { around(n - 1) }
        show(add(0) { 3 })
        begin
          show(around(2))
        rescue Boom
          show(2)
        end
      RUBY

      it { is_expected.to eq("4\n2\n") }
    end

    context "with a block that calls the method around it on every path" do
      let(:program_text) { <<~RUBY }
        def fixed(a = yield) = 1.5
        def endless(n) = fixed { endless(n - 1) }
        endless(3)
      RUBY

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:29: cannot determine the return type of 'endless'") }
    end
  end
end

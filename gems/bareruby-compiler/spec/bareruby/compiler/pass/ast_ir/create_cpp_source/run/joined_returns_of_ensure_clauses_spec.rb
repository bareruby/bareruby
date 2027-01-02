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
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        Primitive.native_def :show, function: :show_text, returns: nil, parameters: { value: String }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        def raise(...) = Primitive.raise_exception(...)
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :===, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class String
      end
      class Exception
      end
      class StandardError < Exception
      end
      class LocalJumpError < StandardError
      end
      class Box
        attr_reader :value
        def initialize(value) = @value = value
      end
      # Calls of a method that names its block are not expanded, and those of a method that only yields are.
      def pass(n, &b) = b.call(n)
      def expand(n) = yield(n)
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      void BareRuby::Object::show_text(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::puts("");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
      int32_t BareRuby::Integer::minus(int32_t self, int32_t other) { return self - other; }
      bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      bool BareRuby::Integer::same(int32_t self, int32_t other) { return self == other; }
    CPP

    context "with return of a method that calls itself next to return in a block" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            pass(k) { |x| return x + 40 if x == 2 }
            return find(k - 1) if k == 3
            1
          ensure
            show(k)
          end
        end
        show(find(3))
        show(find(1))
      RUBY

      it { is_expected.to eq("2\n3\n42\n1\n1\n") }
    end

    context "with return without a value next to return in a block" do
      let(:program_text) { <<~RUBY }
        def visit(k)
          begin
            pass(k) { |x| return if x == 2 }
            return visit(k - 1) if k == 3
          ensure
            show(k)
          end
          show(9)
        end
        visit(3)
        visit(1)
      RUBY

      it { is_expected.to eq("2\n3\n1\n9\n") }
    end

    context "with an integer or nil as the values of the returns" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            pass(k) { |x| return nil if x == 2; return x if x == 1 }
            return nil if k == 5
            return find(k - 2) if 2 < k
            7
          ensure
            show(k)
          end
        end
        show(find(3))
        show(find(4))
        show(find(5))
        show(find(0))
      RUBY

      it { is_expected.to eq("1\n3\n1\n2\n4\nnil\n5\nnil\n0\n7\n") }
    end

    context "with strings as the values of the returns" do
      let(:program_text) { <<~RUBY }
        def name(k)
          begin
            pass(k) { |x| return "block \#{x}" if x == 2 }
            return name(k - 1) if 2 < k
            "end \#{k}"
          ensure
            show("ensure \#{k}")
          end
        end
        show(name(4))
        show(name(1))
      RUBY

      it { is_expected.to eq("ensure 2\nensure 3\nensure 4\nblock 2\nensure 1\nend 1\n") }
    end

    context "with instances as the values of the returns" do
      let(:program_text) { <<~RUBY }
        def box(k)
          begin
            pass(k) { |x| return Box.new(x + 40) if x == 2 }
            return box(k - 1) if 2 < k
            Box.new(k)
          ensure
            show(k)
          end
        end
        show(box(4).value)
        show(box(1).value)
      RUBY

      it { is_expected.to eq("2\n3\n4\n42\n1\n1\n") }
    end

    context "with a call as the value of a return that a block ends" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            return pass(k) { |x| return x + 40 if x == 2; 7 }
          ensure
            show(k)
          end
        end
        show(find(3))
        show(find(2))
      RUBY

      it { is_expected.to eq("3\n7\n2\n42\n") }
      it { expect(files.fetch("main.cpp").scan("Object::show(k_").size).to eq(2) }
    end

    context "with a variable that the value of a return assigns after the call that a block ends" do
      let(:program_text) { <<~RUBY }
        def find(k)
          v = nil
          begin
            return (r = pass(k) { |x| return x + 40 if x == 2; 7 }; v = 5; r)
          ensure
            show(v)
          end
        end
        show(find(3))
        show(find(2))
      RUBY

      it { is_expected.to eq("5\n7\nnil\n42\n") }
    end

    context "with two calls in the value of a return that blocks end" do
      let(:program_text) { <<~RUBY }
        def sum(k)
          v = nil
          begin
            return pass(k) { |x| return 40 if x == 2; 1 } + (v = 5; pass(k) { |x| return 50 if x == 4; 2 })
          ensure
            show(v)
          end
        end
        show(sum(3))
        show(sum(2))
        show(sum(4))
      RUBY

      it { is_expected.to eq("5\n3\nnil\n40\n5\n50\n") }
    end

    context "with a block written in place of its call that ends earlier runs and this run" do
      let(:program_text) { <<~RUBY }
        def climb(k, earlier)
          own = proc { |x| return x + 40 if x == 1 }
          begin
            expand(k) do |q|
              return 9 if q == 5
              earlier.call(q)
              climb(q - 1, own) if 1 < q
              show(q + 500)
            end
            8
          ensure
            show(k)
          end
        end
        show(climb(1, proc { |x| x }))
        show(climb(3, proc { |x| x }))
        show(climb(5, proc { |x| x }))
      RUBY

      it { is_expected.to eq("501\n1\n8\n1\n2\n503\n3\n8\n5\n9\n") }
    end

    context "with a block written in place of its call that ends earlier runs through two inner clauses" do
      let(:program_text) { <<~RUBY }
        def climb(k, earlier)
          own = proc { |x| return x + 40 if x == 1; return x + 60 if x == 102 }
          begin
            expand(k) do |q|
              begin
                earlier.call(q)
              ensure
                show(q + 10)
              end
              begin
                earlier.call(q + 100)
              ensure
                show(q + 20)
              end
              climb(q - 1, own) if 1 < q
            end
            8
          ensure
            show(k)
          end
        end
        show(climb(2, proc { |x| x }))
        show(climb(4, proc { |x| x }))
      RUBY

      it { is_expected.to eq("12\n22\n11\n1\n2\n41\n14\n24\n13\n23\n12\n22\n2\n3\n4\n8\n") }
    end

    context "with ensure clauses in each other" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            begin
              pass(k) { |x| return x + 40 if x == 2 }
              return find(k - 1) if 2 < k
            ensure
              show(k)
            end
          ensure
            show(k + 100)
          end
          1
        end
        show(find(3))
        show(find(1))
      RUBY

      it { is_expected.to eq("2\n102\n3\n103\n42\n1\n101\n1\n") }
    end

    context "with an outer ensure clause that reads a variable that the value of a return assigns" do
      let(:program_text) { <<~RUBY }
        def find(k)
          v = nil
          begin
            begin
              return (r = pass(k) { |x| return x + 40 if x == 2; 7 }; v = 5; r)
            ensure
              show(k)
            end
          ensure
            show(v)
          end
        end
        show(find(3))
        show(find(2))
      RUBY

      it { is_expected.to eq("3\n5\n7\n2\nnil\n42\n") }
    end

    context "with returns out of a rescue clause and an else clause" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            raise(StandardError) if k == 3
          rescue StandardError
            pass(k) { |x| return x + 60 if x == 9 }
            return find(k - 1)
          else
            pass(k) { |x| return x + 40 if x == 2 }
            return find(k + 1) if k == 1
            6
          ensure
            show(k)
          end
        end
        show(find(3))
        show(find(1))
        show(find(4))
      RUBY

      it { is_expected.to eq("2\n3\n42\n2\n1\n42\n4\n6\n") }
    end

    context "with returns out of a rescue clause that retries" do
      let(:program_text) { <<~RUBY }
        def find(k)
          runs = 0
          begin
            runs = runs + 1
            raise(StandardError) if runs == 1 && 2 < k
            6
          rescue StandardError
            begin
              pass(k) { |x| return x + 40 if x == 3 }
              return find(k - 7) if k == 9
              retry
            ensure
              show(runs + 20)
            end
          ensure
            show(k)
          end
        end
        show(find(9))
        show(find(3))
        show(find(4))
      RUBY

      it { is_expected.to eq("2\n21\n9\n6\n21\n3\n43\n21\n4\n6\n") }
    end

    context "with return in the ensure clause that takes the place of the waiting ones" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            pass(k) { |x| return x + 40 if x == 2 }
            return find(k - 1) if 2 < k
            1
          ensure
            show(k)
            return 700 if k == 3
          end
        end
        show(find(4))
        show(find(2))
      RUBY

      it { is_expected.to eq("2\n3\n4\n700\n2\n42\n") }
    end

    context "with break and next in a loop through the clause of the returns" do
      let(:program_text) { <<~RUBY }
        def find(k)
          i = 0
          while i < 3
            i = i + 1
            begin
              next if i == 1
              pass(k) { |x| return x + 40 if x == 2 }
              break if i == 3
              return find(k - 1) if 2 < k
            ensure
              show(i)
            end
          end
          7
        end
        show(find(3))
        show(find(1))
      RUBY

      it { is_expected.to eq("1\n1\n2\n2\n42\n1\n2\n3\n7\n") }
    end

    context "with the returns in a loop in another loop" do
      let(:program_text) { <<~RUBY }
        def find(k)
          box = nil
          i = 0
          while (box = Box.new(i); i < 2)
            i = i + 1
            j = 0
            while j < 2
              j = j + 1
              begin
                box = Box.new(i + j)
                pass(k) { |x| return box.value + 40 if x == 2 && i == 2 }
                return find(k - 1) if k == 3 && j == 2
                next if j == 1
              ensure
                show(box.value)
              end
            end
          end
          box.value
        end
        show(find(3))
        show(find(1))
      RUBY

      it { is_expected.to eq("2\n2\n3\n3\n3\n43\n2\n3\n3\n4\n2\n") }
    end

    context "with the returns in a case and as its value" do
      let(:program_text) { <<~RUBY }
        def find(k)
          v = nil
          begin
            case k
            when 5 then return find(k - 1)
            end
            return case pass(k) { |x| return x + 40 if x == 2; x }
                   when 3 then v = 5; find(k - 1)
                   when (v = 6; pass(k) { |x| return x + 50 if x == 4; x }) then 8
                   end
          ensure
            show(v)
          end
        end
        show(find(3))
        show(find(5))
        show(find(1))
      RUBY

      it { is_expected.to eq("nil\n5\n42\n6\nnil\n54\n6\n8\n") }
    end

    context "with break and next in a block through the clause of the returns" do
      let(:program_text) { <<~RUBY }
        def find(k)
          pass(k) do |a|
            begin
              pass(a) { |x| return x + 40 if x == 2 }
              return find(a - 1) if a == 3
              break 8 if a == 4
              next 9 if a == 5
              1
            ensure
              show(a)
            end
          end
        end
        show(find(3))
        show(find(4))
        show(find(5))
      RUBY

      it { is_expected.to eq("2\n3\n42\n4\n8\n5\n9\n") }
    end

    context "with yield, Proc#call and super that blocks end" do
      let(:program_text) { <<~RUBY }
        class Walker
          def walk(k, &b) = b.call(k)
        end
        class Finder < Walker
          def walk(k, &b)
            found = proc { |x| return x + 60 if x == 1 }
            begin
              yield(k)
              found.call(k)
              super(k) { |x| return x + 40 if x == 2 }
              return walk(k - 1, &found) if k == 5
              return walk(k - 1, &b) if 2 < k
              7
            ensure
              show(k)
            end
          end
        end
        def run(k) = Finder.new.walk(k) { |x| return 90 if x == 6 }
        show(run(1))
        show(run(5))
        show(run(6))
        show(run(0))
      RUBY

      it { is_expected.to eq("1\n61\n2\n3\n4\n5\n42\n6\n90\n0\n7\n") }
    end

    context "with calls whose values nothing uses" do
      let(:program_text) { <<~RUBY }
        def find(k)
          begin
            pass(k) { |x| return x + 40 if x == 2 }
            find(k - 1) if 2 < k
            return find(k - 2) if k == 5
            1
          ensure
            show(k)
          end
        end
        find(3)
        show(find(5))
      RUBY

      it { is_expected.to eq("2\n3\n2\n3\n4\n2\n3\n5\n1\n") }
    end
  end
end

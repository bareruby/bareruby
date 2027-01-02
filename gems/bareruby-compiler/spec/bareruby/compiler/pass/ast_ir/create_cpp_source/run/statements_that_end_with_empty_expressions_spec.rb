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
        def ! = self ? false : true
      end
      class Object < BasicObject
        def raise(...) = Primitive.raise_exception(...)
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Bool }
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
        def to_s = "none"
        def or_zero = 0
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
      end
      class String
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Proc
        def call(...) = Primitive.proc_call(...)
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Box
        attr_accessor :item
        def initialize(item)
          @item = item
        end
      end
      def give(number) = yield(number)
      def maybe(&block) = block ? block.call : 60
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show(bool value) { std::puts(value ? "true" : "false"); }
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      void BareRuby::Object::show_nil() { std::puts("nil"); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
    CPP

    context "with values of assignments to a local variable" do
      let(:program_text) { <<~RUBY }
        number = (show(1); 3; ())
        show(number)
        number = begin; show(2); 4; begin; end; end
        show(number)
        number = (5; (); (6; (())))
        show(number)
      RUBY

      it { is_expected.to eq("1\nnil\n2\nnil\nnil\n") }
    end

    context "with values of assignments to other variables, a constant, an attribute and an element" do
      let(:program_text) { <<~RUBY }
        show(@own = (3; ()))
        show($shared = (3; ()))
        show(LIMIT = (3; ()))
        box = Box.new(1)
        box.item = (3; ())
        show(box.item)
        array = [nil, 5]
        array[0] = (3; ())
        show(array[0])
      RUBY

      it { is_expected.to eq("nil\nnil\nnil\nnil\nnil\n") }
    end

    context "with values of logical assignments" do
      let(:program_text) { <<~RUBY }
        first = nil
        first ||= (3; ())
        show(first)
        second = 4
        second &&= (3; ())
        show(second)
        box = Box.new(nil)
        box.item ||= (3; ())
        show(box.item)
      RUBY

      it { is_expected.to eq("nil\nnil\nnil\n") }
    end

    context "with arguments" do
      let(:program_text) { <<~RUBY }
        def same(value) = value
        def named(value:) = value
        show((3; ()))
        show(same((show(1); 3; ())))
        show(named(value: (show(2); 3; begin; end)))
        show(Box.new((3; ())).item)
        def pass = yield((3; ()))
        pass { |value| show(value) }
        show(maybe(&(show(4); -> { 5 }; ())))
      RUBY

      it { is_expected.to eq("nil\n1\nnil\n2\nnil\nnil\nnil\n4\n60\n") }
    end

    context "with an argument of super and a class variable" do
      let(:program_text) { <<~RUBY }
        class Crate < Box
          def initialize(item) = super((show(item); item; ()))
          def share = @@shared = (3; begin; end)
        end
        crate = Crate.new(1)
        show(crate.item)
        show(crate.share)
      RUBY

      it { is_expected.to eq("1\nnil\nnil\n") }
    end

    context "with a receiver, the elements of an array and an interpolated string" do
      let(:program_text) { <<~'RUBY' }
        show((3; ()).or_zero)
        array = [(3; ()), (4; 5)]
        show(array[0])
        show(array[1])
        show("a#{3; ()}b#{(4; begin; end)}c")
      RUBY

      it { is_expected.to eq("0\nnil\n5\nanonebnonec\n") }
    end

    context "with the bodies of methods" do
      let(:program_text) { <<~RUBY }
        def long
          show(1)
          3
          ()
        end
        def short = (3; begin; end)
        show(long)
        show(short)
      RUBY

      it { is_expected.to eq("1\nnil\nnil\n") }
    end

    context "with the bodies of blocks and lambdas" do
      let(:program_text) { <<~RUBY }
        show(give(1) { |number| show(number); number; () })
        show(maybe { 3; begin; end })
        show(-> { show(2); 3; () }.call)
        show(proc { 3; () }.call)
      RUBY

      it { is_expected.to eq("1\nnil\nnil\n2\nnil\nnil\n") }
    end

    context "with the body of a class" do
      let(:program_text) { <<~RUBY }
        value = class Box
          3
          ()
        end
        show(value)
      RUBY

      it { is_expected.to eq("nil\n") }
    end

    context "with the branches of if and unless" do
      let(:program_text) { <<~RUBY }
        def choose(number)
          if number < 2 then 3; () elsif number < 4 then 5; () else 6 end
        end
        def refuse(number) = unless number < 2 then 3; () else 4 end
        def pick(number) = number < 2 ? (3; ()) : 4
        def guard(number) = ((3; ()) if number < 2)
        show(choose(1)); show(choose(3)); show(choose(5))
        show(refuse(1)); show(refuse(3))
        show(pick(1)); show(pick(3))
        show(guard(1)); show(guard(3))
      RUBY

      it { is_expected.to eq("nil\nnil\n6\n4\nnil\nnil\n4\nnil\nnil\n") }
    end

    context "with the clauses of case" do
      let(:program_text) { <<~RUBY }
        def choose(number)
          case
          when (show(1); 3; ()) then 2
          when number < 2 then 3; ()
          when number < 4 then 5
          else 6; ()
          end
        end
        show(choose(1)); show(choose(3)); show(choose(5))
      RUBY

      it { is_expected.to eq("1\nnil\n1\n5\n1\nnil\n") }
    end

    context "with the conditions of if, unless, the conditional operator and !" do
      let(:program_text) { <<~RUBY }
        if (show(1); 3; ()) then show(2) else show(3) end
        unless (show(4); 3; ()) then show(5) else show(6) end
        show((3; begin; end) ? 7 : 8)
        show(!(3; ()))
      RUBY

      it { is_expected.to eq("1\n3\n4\n5\n8\ntrue\n") }
    end

    context "with the conditions of loops" do
      let(:program_text) { <<~RUBY }
        while (show(1); 3; ())
          show(2)
          break
        end
        number = 0
        until (number += 1; 3; ())
          show(number)
          break if 2 < number
        end
      RUBY

      it { is_expected.to eq("1\n1\n2\n3\n") }
    end

    context "with the sides of && and ||" do
      let(:program_text) { <<~RUBY }
        show((3; ()) && show(4))
        show(5 && (3; ()))
        show((3; ()) || 6)
        nothing = nil
        show(nothing || (3; ()))
      RUBY

      it { is_expected.to eq("nil\nnil\n6\nnil\n") }
    end

    context "with the body and the rescue clause of begin" do
      let(:program_text) { <<~RUBY }
        def rescued(number)
          raise(StandardError) if number < 2
          3
          ()
        rescue StandardError
          4
          begin; end
        end
        show(rescued(1))
        show(rescued(3))
      RUBY

      it { is_expected.to eq("nil\nnil\n") }
    end

    context "with the else clause of begin" do
      let(:program_text) { <<~RUBY }
        def completed(number)
          raise(StandardError) if number < 2
        rescue StandardError
          3
        else
          4
          ()
        end
        show(completed(1))
        show(completed(3))
      RUBY

      it { is_expected.to eq("3\nnil\n") }
    end

    context "with the ensure clause of begin" do
      let(:program_text) { <<~RUBY }
        def closed(number)
          return 3 if number < 2
          4
          ()
        ensure
          show(1)
          ()
        end
        show(closed(1))
        show(closed(3))
      RUBY

      it { is_expected.to eq("1\n3\n1\nnil\n") }
    end

    context "with rescue modifiers" do
      let(:program_text) { <<~RUBY }
        def fail = raise(StandardError)
        value = (3; ()) rescue 4
        show(value)
        value = fail rescue (3; ())
        show(value)
      RUBY

      it { is_expected.to eq("nil\nnil\n") }
    end

    context "with the values of return, break and next" do
      let(:program_text) { <<~RUBY }
        def leave
          return (3; ())
        end
        show(leave)
        show(give(1) { break (3; ()) })
        show(give(1) { next (3; ()) })
        value = while true do break (3; ()) end
        show(value)
      RUBY

      it { is_expected.to eq("nil\nnil\nnil\nnil\n") }
    end

    context "with default values" do
      let(:program_text) { <<~RUBY }
        def both(first = (show(1); 3; ()), second: (show(2); 4; ()))
          show(first)
          show(second)
        end
        both
        both(5, second: 6)
        ->(value = (3; ())) { show(value) }.call
      RUBY

      it { is_expected.to eq("1\n2\nnil\nnil\n5\n6\nnil\n") }
    end

    context "with empty parentheses and an empty begin as default values" do
      let(:program_text) { <<~RUBY }
        def both(first = (), second: begin; end)
          show(first)
          show(second)
        end
        both
        both(5, second: 6)
        ->(value = ()) { show(value) }.call
      RUBY

      it { is_expected.to eq("nil\nnil\n5\n6\nnil\n") }
    end

    context "with a new string before the empty parentheses" do
      let(:program_text) { <<~RUBY }
        def name(number)
          if number < 2
            "m\#{number}"
            ()
          else
            "k\#{number}"
          end
        end
        show(name(1) || "none")
        show(name(3) || "none")
      RUBY

      it { is_expected.to eq("none\nk3\n") }
    end

    context "with empty expressions before the last statement" do
      let(:program_text) { <<~RUBY }
        show((1; (); 3))
        show(((); begin; end; 4))
        show(((1; ()); 5))
      RUBY

      it { is_expected.to eq("3\n4\n5\n") }
    end

    context "with a constant read through empty parentheses" do
      let(:core_text) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        LIMIT = 5
      RUBY
      let(:program_text) { "()::LIMIT\n" }

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot resolve constant LIMIT") }
    end

    context "with a constant assigned through empty parentheses" do
      let(:core_text) { "" }
      let(:program_text) { "()::LIMIT = 5\n" }

      it { expect { output }.to raise_error(BareRuby::Compiler::Error, "main.rb:1: cannot resolve constant LIMIT") }
    end
  end
end

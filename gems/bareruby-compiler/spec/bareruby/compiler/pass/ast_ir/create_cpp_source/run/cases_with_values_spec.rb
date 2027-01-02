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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        Primitive.native_def :same_text, function: :same_text, returns: Bool, parameters: { left: String, right: String }
        def raise(...) = Primitive.raise_exception(...)
      end
      class NilClass
        def ===(other) = other ? false : true
      end
      class String
        def ===(other) = same_text(self, other)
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
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :===, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class MatchError < StandardError
      end
      class Item
        attr_reader :size
        def initialize(size)
          @size = size
        end
      end
      class Below
        def initialize(limit)
          @limit = limit
        end
        def ===(item) = item.size < @limit
      end
      def told(n)
        show("#{n}")
        n
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      #include <cstring>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      bool BareRuby::Object::same_text(BareRuby::String* left, BareRuby::String* right) {
        return left->length == right->length && std::memcmp(left->bytes, right->bytes, left->length) == 0;
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with a case whose value and conditions show when they are evaluated" do
      let(:program_text) { <<~RUBY }
        case told(3)
        when told(1), told(2) then show("low")
        when told(4), told(3), told(5) then show("found")
        when told(6) then show("high")
        else show("else")
        end
      RUBY

      it { is_expected.to eq("3\n1\n2\n4\n3\nfound\n") }
    end

    context "with a case in an argument whose value and conditions show when they are evaluated" do
      let(:program_text) { <<~RUBY }
        told(told(1) + case told(3) when told(2) then 5 when told(4), told(3) then told(6) else 7 end)
      RUBY

      it { is_expected.to eq("1\n3\n2\n4\n3\n6\n7\n") }
    end

    context "with cases whose conditions do not match, with and without an else" do
      let(:program_text) { <<~RUBY }
        def name(n)
          case n
          when 1 then "one"
          end
        end
        case 2
        when 1 then show("one")
        else show("else")
        end
        show(name(1) || "nil")
        show(name(2) || "nil")
      RUBY

      it { is_expected.to eq("else\none\nnil\n") }
    end

    context "with cases whose results a local variable and a return take" do
      let(:program_text) { <<~RUBY }
        def name(n)
          return case n when 1 then "one" else "many" end
        end
        text = case 2
               when 1 then "first"
               when 2, 3 then "second"
               else "last"
               end
        show(text)
        show(name(1))
        show(name(2))
      RUBY

      it { is_expected.to eq("second\none\nmany\n") }
    end

    context "with a case whose value may be nil" do
      let(:program_text) { <<~RUBY }
        def low(n) = n < 3 ? n : nil
        def name(n)
          case low(n)
          when nil then "nil"
          when 1 then "one"
          else "else"
          end
        end
        show(name(1))
        show(name(2))
        show(name(3))
      RUBY

      it { is_expected.to eq("one\nelse\nnil\n") }
    end

    context "with cases whose value is nil and shows when it is evaluated" do
      let(:program_text) { <<~RUBY }
        case show("value")
        when nil then show("nil")
        end
        show(case show("value") when nil then "nil" else "else" end)
      RUBY

      it { is_expected.to eq("value\nnil\nvalue\nnil\n") }
    end

    context "with a case whose value is a class" do
      let(:program_text) { <<~RUBY }
        class Small
          def self.size = 1
          def self.===(other) = other.size < 2
        end
        class Large
          def self.size = 2
        end
        def chosen
          show("value")
          Large
        end
        case chosen
        when Small then show("small")
        else show("else")
        end
      RUBY

      it { is_expected.to eq("value\nelse\n") }
    end

    context "with a loop whose case makes a string for its value and its conditions" do
      let(:program_text) { <<~'RUBY' }
        i = 0
        while i < 4
          case "m#{i}"
          when "m#{0}" then show("first")
          when "m2" then show("n#{i}")
          else show("else")
          end
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("first\nelse\nn2\nelse\n") }
    end

    context "with a loop whose case makes an instance for its value and its conditions" do
      let(:program_text) { <<~RUBY }
        i = 0
        while i < 3
          case Item.new(i)
          when Below.new(1) then show("none")
          when Below.new(2) then show("one")
          else show("many")
          end
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("none\none\nmany\n") }
    end

    context "with a case whose condition assigns the variable that gives its value" do
      let(:program_text) { <<~RUBY }
        n = 1
        case n
        when (n = 2) then show("condition")
        when 1 then told(n)
        end
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with cases in the value, a condition and the statements of a case" do
      let(:program_text) { <<~RUBY }
        def name(a, b)
          case case a when 1 then b else 9 end
          when case b when 2 then 2 else 0 end
            case a
            when 1 then "inner"
            else "never"
            end
          when 3 then "three"
          else "else"
          end
        end
        show(name(1, 2))
        show(name(1, 3))
        show(name(2, 3))
      RUBY

      it { is_expected.to eq("inner\nthree\nelse\n") }
    end

    context "with cases whose value and conditions return" do
      let(:program_text) { <<~RUBY }
        def value(n)
          case (return "left" if n < 2; n)
          when 2 then "two"
          else "else"
          end
        end
        def condition(n)
          case n
          when 1, (return "left" if n < 3; 4) then "found"
          else "else"
          end
        end
        show(value(1))
        show(value(2))
        show(condition(1))
        show(condition(2))
        show(condition(4))
        show(condition(5))
      RUBY

      it { is_expected.to eq("left\ntwo\nfound\nleft\nfound\nelse\n") }
    end

    context "with cases whose value always raises" do
      let(:program_text) { <<~RUBY }
        def failing = raise(MatchError)
        def name
          case failing
          when told(1) then "one"
          else "else"
          end
        end
        begin
          case failing
          when told(1) then show("one")
          end
        rescue MatchError
          show("statement")
        end
        begin
          told(1 + case failing when told(1) then 2 else 3 end)
        rescue MatchError
          show("argument")
        end
        begin
          show(name)
        rescue MatchError
          show("method")
        end
      RUBY

      it { is_expected.to eq("statement\nargument\nmethod\n") }
    end

    context "with a case whose value shows before its first condition raises" do
      let(:program_text) { <<~RUBY }
        def failing = raise(MatchError)
        begin
          case told(3)
          when failing then show("found")
          else show("else")
          end
        rescue MatchError
          show("rescued")
        end
      RUBY

      it { is_expected.to eq("3\nrescued\n") }
    end

    context "with cases whose second condition always raises" do
      let(:program_text) { <<~RUBY }
        def failing = raise(MatchError)
        def name(n)
          case n
          when told(1), failing then "found"
          else "else"
          end
        end
        begin
          case 4
          when told(1), failing then show("found")
          else show("else")
          end
        rescue MatchError
          show("statement")
        end
        begin
          told(1 + case 4 when told(1), failing then 2 else 3 end)
        rescue MatchError
          show("argument")
        end
        begin
          show(name(1))
          show(name(4))
        rescue MatchError
          show("method")
        end
      RUBY

      it { is_expected.to eq("1\nstatement\n1\nargument\n1\nfound\n1\nmethod\n") }
    end

    context "with cases whose second when has a condition that always raises" do
      let(:program_text) { <<~RUBY }
        def failing = raise(MatchError)
        def name(n)
          case n
          when told(1) then "one"
          when failing then "found"
          else "else"
          end
        end
        begin
          case 4
          when told(1) then show("one")
          when failing then show("found")
          else show("else")
          end
        rescue MatchError
          show("statement")
        end
        begin
          told(1 + case 4 when told(1) then 2 when failing then 3 else 5 end)
        rescue MatchError
          show("argument")
        end
        begin
          show(name(1))
          show(name(4))
        rescue MatchError
          show("method")
        end
      RUBY

      it { is_expected.to eq("1\nstatement\n1\nargument\n1\none\n1\nmethod\n") }
    end

    context "with a loop whose case returns, breaks and goes to the next run" do
      let(:program_text) { <<~RUBY }
        def run(n)
          while true
            case n
            when 1 then return "returned"
            when 2 then break
            when 3
              n = 2
              next
            else n = 1
            end
            show("again")
          end
          "broken"
        end
        show(run(1))
        show(run(2))
        show(run(3))
        show(run(4))
      RUBY

      it { is_expected.to eq("returned\nbroken\nbroken\nagain\nreturned\n") }
    end

    context "with a loop whose condition is a case" do
      let(:program_text) { <<~RUBY }
        i = 0
        while case i when 0, 1 then true else false end
          told(i)
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("0\n1\n") }
    end

    context "with cases in a block and a lambda, whose statements jump" do
      let(:program_text) { <<~RUBY }
        def twice
          show(yield(1))
          show(yield(2))
        end
        twice do |n|
          case n
          when 1 then next "next"
          end
          "end"
        end
        name = ->(n) do
          case n
          when 1 then return "return"
          else "else"
          end
        end
        show(name.call(1))
        show(name.call(2))
      RUBY

      it { is_expected.to eq("next\nend\nreturn\nelse\n") }
    end

    context "with cases that raise in a condition and in the statements of a when" do
      let(:program_text) { <<~RUBY }
        class Failing
          def ===(other)
            raise(MatchError) if other < 2
            false
          end
        end
        def name(n)
          case n
          when Failing.new then "never"
          when 2 then raise(MatchError)
          else "else"
          end
        rescue MatchError
          "rescued"
        end
        show(name(1))
        show(name(2))
        show(name(3))
      RUBY

      it { is_expected.to eq("rescued\nrescued\nelse\n") }
    end

    context "with cases whose conditions keep their value" do
      let(:keeper_text) { <<~RUBY }
        class Keeper
          attr_reader :kept
          def ===(value)
            @kept = value
            false
          end
        end
      RUBY

      context "with an instance that a method makes for the value" do
        let(:program_text) { <<~RUBY }
          #{keeper_text}def check(keeper, n)
            case Item.new(n)
            when Below.new(3), keeper then "kept"
            else "else"
            end
          end
          keeper = Keeper.new
          show(check(keeper, 5))
          show(check(Keeper.new, 6))
          show(check(Keeper.new, 2))
          item = keeper.kept
          told(item.size) if item
        RUBY

        it { is_expected.to eq("else\nelse\nkept\n5\n") }
      end

      context "with a string that a loop makes for the value" do
        let(:program_text) { <<~'RUBY' }
          class Publisher
            def ===(text)
              $text = text
              false
            end
          end
          $text = nil
          n = 0
          while n < 4
            before = $text
            case "s#{n}"
            when Publisher.new then show("found")
            when "s2" then show("two")
            end
            show(before) if before
            n += 1
          end
          text = $text
          show(text) if text
        RUBY

        it { is_expected.to eq("s0\ntwo\ns1\ns2\ns3\n") }
      end

      context "with a lambda for the value" do
        let(:program_text) { <<~RUBY }
          #{keeper_text}def check(keeper, n)
            case ->(x) { x + n }
            when keeper then 1
            else 2
            end
          end
          keeper = Keeper.new
          told(check(keeper, 3))
          told(check(Keeper.new, 5))
          add = keeper.kept
          told(add.call(4)) if add
        RUBY

        it { is_expected.to eq("2\n2\n7\n") }
      end

      context "with an array for the value" do
        let(:program_text) { <<~RUBY }
          #{keeper_text}class Array
            def [](index) = Primitive.array_element(index)
          end
          def check(keeper, n)
            case [Item.new(n), Item.new(n + 1)]
            when keeper then 1
            else 2
            end
          end
          keeper = Keeper.new
          told(check(keeper, 6))
          told(check(Keeper.new, 1))
          list = keeper.kept
          told(list[1].size) if list
        RUBY

        it { is_expected.to eq("2\n2\n7\n") }
      end

      context "with a condition that stores a new instance in the value" do
        let(:program_text) { <<~RUBY }
          class Frame
            attr_accessor :item
          end
          class Filler
            def initialize(size)
              @size = size
            end
            def ===(frame)
              frame.item = Item.new(@size)
              true
            end
          end
          def fill(frame, size)
            case frame
            when Filler.new(size) then nil
            end
          end
          first = Frame.new
          second = Frame.new
          fill(first, 4)
          fill(second, 5)
          item = first.item
          told(item.size) if item
          item = second.item
          told(item.size) if item
        RUBY

        it { is_expected.to eq("4\n5\n") }
      end

      context "with cases in the value and a condition of a case" do
        let(:program_text) { <<~RUBY }
          #{keeper_text}def check(first, second, n)
            case (case Item.new(n) when first then Item.new(1) else Item.new(n + 1) end)
            when (case Item.new(n) when Below.new(3) then first else second end) then 1
            else 2
            end
          end
          first = Keeper.new
          second = Keeper.new
          told(check(first, second, 4))
          told(check(Keeper.new, Keeper.new, 7))
          item = first.kept
          told(item.size) if item
          item = second.kept
          told(item.size) if item
        RUBY

        it { is_expected.to eq("2\n2\n4\n5\n") }
      end

      context "with a condition that raises after it keeps the value" do
        let(:program_text) { <<~RUBY }
          class Raiser
            attr_reader :kept
            def ===(item)
              @kept = item
              raise MatchError if 1 < item.size
              false
            end
          end
          def check(raiser, n)
            case Item.new(n)
            when raiser then 1
            else 2
            end
          end
          raiser = Raiser.new
          n = 0
          while n < 4
            begin
              told(check(raiser, n))
            rescue MatchError
              show("raised")
            end
            item = raiser.kept
            told(item.size) if item
            n += 1
          end
        RUBY

        it { is_expected.to eq("2\n0\n2\n1\nraised\n2\nraised\n3\n") }
      end
    end
  end
end

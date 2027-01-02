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
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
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
        attr_accessor :item, :rest
        def initialize(item, rest: nil)
          @item = item
          @rest = rest
        end
        def add(number:) = @item + number
      end
      class Label
        attr_accessor :text
      end
      def add(left:, right: 10) = left + right
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
    CPP

    context "with an assignment to an attribute" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        box.item = (show(3); 9)
        show(box.item)
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end

    context "with an assignment to an attribute of statements between begin and end" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        box.item = begin; show(3); 9; end
        show(box.item)
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end

    context "with the value of an assignment to an attribute" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        number = box.item = (show(3); 9)
        show(number + box.item)
      RUBY

      it { is_expected.to eq("3\n18\n") }
    end

    context "with assignments to an attribute with safe navigation" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number)
        box = pick(5)
        box&.item = (show(3); 9)
        show(box ? box.item : 0)
        pick(1)&.item = (show(4); 9)
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end

    context "with compound assignments to an attribute with safe navigation" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number)
        box = pick(5)
        box&.item += (show(1); 2)
        box&.item &&= (show(3); 4)
        show(box ? box.item : 0)
        pick(1)&.item += (show(6); 7)
      RUBY

      it { is_expected.to eq("1\n3\n4\n") }
    end

    context "with an assignment to an element" do
      let(:program_text) { <<~RUBY }
        array = [1, 2]
        array[0] = (show(3); 9)
        show(array[0])
      RUBY

      it { is_expected.to eq("3\n9\n") }
    end

    context "with operator assignments to variables" do
      let(:program_text) { <<~RUBY }
        class Counter
          @@shared = 1
          def initialize
            @own = 1
          end
          def add
            @own += (show(1); 2)
            @@shared += (show(2); 3)
            @own + @@shared
          end
        end
        x = 1
        x += (show(3); 4)
        show(x)
        $total = 1
        $total += (show(4); 5)
        show($total)
        show(Counter.new.add)
      RUBY

      it { is_expected.to eq("3\n5\n4\n6\n1\n2\n7\n") }
    end

    context "with operator assignments to constants" do
      let(:program_text) { <<~RUBY }
        class Limits
          LOW = 1
        end
        HIGH = 2
        HIGH += (show(3); 4)
        Limits::LOW += (show(5); 6)
        show(HIGH)
        show(Limits::LOW)
      RUBY

      it { is_expected.to eq("3\n5\n6\n7\n") }
    end

    context "with operator assignments to an attribute and an element" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        box.item += (show(3); 9)
        show(box.item)
        array = [1, 2]
        array[1] += (show(4); 8)
        show(array[1])
      RUBY

      it { is_expected.to eq("3\n10\n4\n10\n") }
    end

    context "with logical assignments to an attribute and an element" do
      let(:program_text) { <<~RUBY }
        box = Box.new(nil)
        box.item ||= (show(1); 2)
        box.item ||= (show(3); 4)
        box.item &&= (show(5); 6)
        show(box.item || 0)
        array = [nil, 7]
        array[0] ||= (show(8); 9)
        show(array[0] || 0)
      RUBY

      it { is_expected.to eq("1\n5\n6\n8\n9\n") }
    end

    context "with an operator assignment whose value assigns to the same variable" do
      let(:program_text) { <<~RUBY }
        x = 5
        x += (x = 2; x + 1)
        show(x)
      RUBY

      it { is_expected.to eq("8\n") }
    end

    context "with an assignment to an attribute whose value assigns to the variable of the receiver" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1)
        first = box
        box.item = (box = Box.new(5); 3)
        show(box.item)
        show(first.item)
      RUBY

      it { is_expected.to eq("5\n3\n") }
    end

    context "with the condition of a loop" do
      let(:program_text) { <<~RUBY }
        box = Box.new(0)
        while (box.item += (show(8); 1)) < 3
          show(box.item)
        end
      RUBY

      it { is_expected.to eq("8\n1\n8\n2\n8\n") }
    end

    context "with keyword arguments of a method" do
      let(:program_text) { <<~RUBY }
        show(add(left: (show(1); 2), right: begin; show(3); 4; end))
        show(add(left: (x = 5; x + 1)) + x)
      RUBY

      it { is_expected.to eq("1\n3\n6\n21\n") }
    end

    context "with a keyword argument of new" do
      let(:program_text) { <<~RUBY }
        rest = Box.new(1, rest: (show(2); Box.new(3))).rest
        show(rest.item) if rest
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with keyword arguments of calls with safe navigation" do
      let(:program_text) { <<~RUBY }
        def pick(number) = number < 2 ? nil : Box.new(number)
        show(pick(5)&.add(number: (show(1); 2)) || 0)
        show(pick(1)&.add(number: (show(3); 4)) || 0)
      RUBY

      it { is_expected.to eq("1\n7\n0\n") }
    end

    context "with a keyword argument of super" do
      let(:program_text) { <<~RUBY }
        class Wide < Box
          def add(number:) = super(number: (show(number); number + 1))
        end
        show(Wide.new(5).add(number: 2))
      RUBY

      it { is_expected.to eq("2\n8\n") }
    end

    context "with a keyword argument of a lambda" do
      let(:program_text) { <<~RUBY }
        double = ->(number:) { number + number }
        show(double.call(number: (show(1); 2)))
      RUBY

      it { is_expected.to eq("1\n4\n") }
    end

    context "with keyword arguments of a block that an object keeps" do
      let(:program_text) { <<~RUBY }
        class Keeper
          def keep(&block)
            @block = block
            yield(number: (show(1); 2))
          end
          def run
            block = @block
            block.call(number: (show(3); 4)) if block
          end
        end
        keeper = Keeper.new
        keeper.keep { |number:| show(number) }
        keeper.run
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end

    context "with a keyword argument that a method forwards" do
      let(:program_text) { <<~RUBY }
        def forward(...) = add(...)
        show(forward(left: (show(1); 2), right: 3))
      RUBY

      it { is_expected.to eq("1\n5\n") }
    end

    context "with returns before the last statement" do
      let(:program_text) { <<~RUBY }
        def write(box, number)
          box.item = (return 5 if number < 2; number)
          box.item + 10
        end
        def sum(number)
          x = 1
          x += (return 6 if number < 2; number)
          x
        end
        def pass(number) = add(left: (return 7 if number < 2; number))
        show(write(Box.new(0), 1))
        show(write(Box.new(0), 3))
        show(sum(1))
        show(sum(3))
        show(pass(1))
        show(pass(3))
      RUBY

      it { is_expected.to eq("5\n13\n6\n4\n7\n13\n") }
    end

    context "with a break and a next before the last statement" do
      let(:program_text) { <<~RUBY }
        x = 0
        sum = 0
        while x < 9
          x = x + 1
          sum += (next if x < 3; break if 4 < x; x)
        end
        show(x)
        show(sum)
      RUBY

      it { is_expected.to eq("5\n7\n") }
    end

    context "with a raise before the last statement" do
      let(:program_text) { <<~RUBY }
        def pass(number)
          add(left: (raise(StandardError) if number < 2; number))
        rescue StandardError
          5
        end
        show(pass(1))
        show(pass(3))
      RUBY

      it { is_expected.to eq("5\n13\n") }
    end

    context "with new objects that a loop keeps" do
      let(:program_text) { <<~RUBY }
        x = 0
        box = Box.new(0)
        while x < 3
          x = x + 1
          box.rest = (older = box.rest; Box.new(x, rest: (show(x); older)))
        end
        node = box.rest
        while node
          show(node.item)
          node = node.rest
        end
      RUBY

      it { is_expected.to eq("1\n2\n3\n3\n2\n1\n") }
    end

    context "with new strings that a loop keeps" do
      let(:program_text) { <<~RUBY }
        label = Label.new
        older = Label.new
        x = 0
        while x < 3
          x = x + 1
          label.text = (older.text = label.text; "m\#{x}")
        end
        show(older.text || "nil")
        show(label.text || "nil")
      RUBY

      it { is_expected.to eq("m2\nm3\n") }
    end

    context "with empty parentheses and an empty begin" do
      let(:program_text) { <<~RUBY }
        box = Box.new(1, rest: Box.new(2))
        box.rest = ()
        show(box.rest ? 1 : 2)
        box.rest ||= begin; end
        show(box.rest ? 3 : 4)
        array = [nil, box]
        array[1] = ()
        show(array[1] ? 5 : 6)
        show(Box.new(1, rest: ()).rest ? 7 : 8)
      RUBY

      it { is_expected.to eq("2\n4\n6\n8\n") }
    end
  end
end

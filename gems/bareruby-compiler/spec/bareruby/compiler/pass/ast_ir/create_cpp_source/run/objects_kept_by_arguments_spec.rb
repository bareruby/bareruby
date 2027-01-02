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
      class NilClass
        def nil? = true
      end
      class Array
        def [](index) = Primitive.array_element(index)
        def []=(index, value)
          Primitive.array_store(index, value)
        end
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Node
        attr_accessor :value, :rest
        def initialize(value, rest)
          @value = value
          @rest = rest
        end
      end
      class Count
        attr_accessor :n
        def initialize = @n = 0
        def more?(limit)
          @n = @n + 1
          @n < limit
        end
      end
      # The nodes take the places that the earlier calls left.
      def overwrite(n)
        return nil if n == 0
        Node.new(n, overwrite(n - 1))
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that adds nodes to a chain that only the caller of its caller reads" do
      let(:program_text) { <<~RUBY }
        def put(holder, c)
          node = holder.rest
          holder.rest = nil
          while c.more?(4)
            node.rest = Node.new(c.n, node.rest)
          end
        end
        def outer(holder, c)
          put(holder, c)
          nil
        end
        n = Node.new(0, nil)
        outer(Node.new(9, n), Count.new)
        overwrite(50)
        while n
          show(n.value)
          n = n.rest
        end
      RUBY

      it { is_expected.to eq("0\n3\n2\n1\n") }
    end

    context "with a method that adds a node to a chain that its caller shares with an argument" do
      let(:program_text) { <<~RUBY }
        def put(holder, value)
          holder.rest.rest = Node.new(value, nil)
          nil
        end
        def run(kept)
          holder = Node.new(9, nil)
          holder.rest = kept.rest
          put(holder, 1)
        end
        kept = Node.new(8, Node.new(0, nil))
        run(kept)
        overwrite(50)
        while kept
          show(kept.value)
          kept = kept.rest
        end
      RUBY

      it { is_expected.to eq("8\n0\n1\n") }
    end

    context "with a method that adds a node to a chain that its caller shares with a global variable" do
      let(:program_text) { <<~RUBY }
        def put(holder, value)
          holder.rest.rest = Node.new(value, nil)
          nil
        end
        def run
          node = Node.new(0, nil)
          $kept = node
          put(Node.new(9, node), 1)
        end
        run
        overwrite(50)
        while $kept
          show($kept.value)
          $kept = $kept.rest
        end
      RUBY

      it { is_expected.to eq("0\n1\n") }
    end

    context "with a method that adds nodes to the chains in two arrays that the caller of its caller reads" do
      let(:program_text) { <<~RUBY }
        def put(lists, c)
          list = lists[0]
          lists[0] = nil
          while c.more?(4)
            list[0] = Node.new(c.n, list[0]) if list
          end
        end
        def outer(lists, c)
          put(lists, c)
          nil
        end
        def show_first(list)
          n = list[0]
          while n
            show(n.value)
            n = n.rest
          end
        end
        first = [Node.new(0, nil)]
        second = [Node.new(8, nil)]
        outer([first], Count.new)
        outer([second], Count.new)
        overwrite(50)
        show_first(first)
        show_first(second)
      RUBY

      it { is_expected.to eq("3\n2\n1\n0\n3\n2\n1\n8\n") }
    end

    context "with a method that puts arrays of nodes in two objects that the caller of its caller reads" do
      let(:program_text) { <<~RUBY }
        class Box
          attr_accessor :items
        end
        class Pair
          attr_accessor :box
          def initialize(box) = @box = box
        end
        def put(pair, c)
          box = pair.box
          pair.box = nil
          while c.more?(4)
            items = box.items
            box.items = [Node.new(c.n, items ? items[0] : nil)]
          end
        end
        def outer(pair, c)
          put(pair, c)
          nil
        end
        def show_items(box)
          items = box.items
          n = items[0] if items
          while n
            show(n.value)
            n = n.rest
          end
        end
        first = Box.new
        second = Box.new
        outer(Pair.new(first), Count.new)
        c = Count.new
        c.n = 1
        outer(Pair.new(second), c)
        overwrite(50)
        show_items(first)
        show_items(second)
      RUBY

      it { is_expected.to eq("3\n2\n1\n3\n2\n") }
    end

    context "with a method that calls another one twice to add nodes to two chains" do
      let(:program_text) { <<~RUBY }
        def put(holder, c)
          node = holder.rest
          holder.rest = nil
          while c.more?(4)
            node.rest = Node.new(c.n, node.rest) if node
          end
        end
        def twice(holder, other, c)
          put(holder, c)
          c.n = 0
          put(other, c)
          nil
        end
        a = Node.new(0, nil)
        b = Node.new(8, nil)
        twice(Node.new(9, a), Node.new(9, b), Count.new)
        overwrite(50)
        n = a
        while n
          show(n.value)
          n = n.rest
        end
        n = b
        while n
          show(n.value)
          n = n.rest
        end
      RUBY

      it { is_expected.to eq("0\n3\n2\n1\n8\n3\n2\n1\n") }
    end

    context "with a loop that calls a method which makes nodes for a node but returns its argument for nil" do
      let(:program_text) { <<~RUBY }
        class NilClass
          def pick(n, holder) = holder
        end
        class Node
          def pick(n, holder) = overwrite(n)
        end
        def show_each(holder)
          holder.rest = overwrite(1)
          i = 0
          while i < 2
            maker = i == 0 ? holder : nil
            node = maker.pick(2, holder)
            while node
              show(node.value)
              node = node.rest
            end
            i += 1
          end
        end
        show_each(Node.new(9, nil))
      RUBY

      it { is_expected.to eq("2\n1\n9\n1\n") }
    end
  end
end

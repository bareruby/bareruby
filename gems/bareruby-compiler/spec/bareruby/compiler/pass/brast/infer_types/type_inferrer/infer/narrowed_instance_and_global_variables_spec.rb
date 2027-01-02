# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def ! = self ? false : true
      end
      module Kernel
        def nil? = false
      end
      class Object < BasicObject
        include Kernel
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class NilClass
        def nil? = true
      end
      class Bool
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
      end
      class Proc
        def call = Primitive.proc_call
      end
      class Exception
      end
      class StandardError < Exception
      end
      class Boom < StandardError
      end
      def boom = Primitive.raise_exception(Boom)
      def pick(chosen, value) = chosen ? value : nil
      def twice
        yield
        yield
      end
    RUBY
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:variable_types) { children(scope, :variables).to_h { [it[:fields][:name], it[:fields][:type]] } }

    context "with reads of an instance variable and a global variable after assignments to them" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        $g = pick(true, 1)
        @v = 3
        $g = 4
        b = @v
        c = $g
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :Int32 }) }
    end

    context "with reads of an instance variable and a global variable after assignments of values that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = 3
        $g = 4
        @v = pick(true, 1)
        $g = pick(true, 1)
        b = @v
        c = $g
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32?, c: :Int32? }) }
    end

    context "with a read of an instance variable after an if that assigns it in both sides" do
      let(:program_text) { <<~RUBY }
        t = true
        @v = pick(true, 1)
        if t
          @v = 3
        else
          @v = 4
        end
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable after an if that assigns it in one side" do
      let(:program_text) { <<~RUBY }
        t = true
        @v = pick(true, 1)
        @v = 3 if t
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after a call of a method that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        def clear
          @v = nil
        end
        @v = 3
        clear
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of a global variable after a call of a method that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        def clear
          $g = nil
        end
        $g = 3
        clear
        b = $g
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a method that reads an instance variable that its caller assigned" do
      let(:program_text) { <<~RUBY }
        def value = @v
        @v = pick(true, 1)
        @v = 3
        b = value
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after a block that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        @v = 3
        twice { @v = nil }
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a lambda that reads an instance variable that the code around it assigned" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v = 3
        reader = -> { @v }
        b = reader.call
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after the code makes a lambda" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v = 3
        reader = -> { 1 }
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable in a rescue clause" do
      let(:program_text) { <<~RUBY }
        def clear
          @v = nil
          boom
        end
        @v = 3
        b = 5
        begin
          clear
        rescue Boom
          b = @v
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of a global variable after the body of a class that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        $g = 3
        class Holder
          $g = nil
        end
        b = $g
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with an if whose condition reads an instance variable that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        if @v
          b = @v
        else
          c = @v
        end
        d = @v
      RUBY

      it { expect(variable_types.slice(:b, :c, :d)).to eq({ b: :Int32, c: :nil, d: :Int32? }) }
    end

    context "with an if whose condition reads a global variable that may be nil" do
      let(:program_text) { <<~RUBY }
        $g = pick(true, 1)
        if $g
          b = $g
        else
          c = $g
        end
        d = $g
      RUBY

      it { expect(variable_types.slice(:b, :c, :d)).to eq({ b: :Int32, c: :nil, d: :Int32? }) }
    end

    context "with an if whose condition reads an instance variable that may be nil, true or false" do
      let(:program_text) { <<~RUBY }
        @f = pick(true, true)
        if @f
          b = @f
        else
          c = @f
        end
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Bool, c: :Bool? }) }
    end

    context "with an if whose condition assigns a value that may be nil to an instance variable" do
      let(:program_text) { <<~RUBY }
        b = 5
        if (@v = pick(true, 1))
          b = @v
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an if whose condition assigns a value that may be nil to a global variable" do
      let(:program_text) { <<~RUBY }
        b = 5
        if ($g = pick(true, 1))
          b = $g
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a while whose condition reads an instance variable that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        b = 5
        while @v
          b = @v
          @v = nil
        end
        c = @v
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :nil }) }
    end

    context "with an && whose left side reads an instance variable that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        b = 5
        @v && (b = @v)
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with an if whose truthy side calls a method that assigns nil to the instance variable it tested" do
      let(:program_text) { <<~RUBY }
        def clear
          @v = nil
        end
        @v = pick(true, 1)
        b = 5
        if @v
          clear
          b = @v
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with an if whose condition calls a method whose body is true for nil on an instance variable" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        if @v.nil?
          b = @v
        else
          c = @v
        end
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :nil, c: :Int32 }) }
    end

    context "with an if whose condition calls a method whose body is true for nil on a global variable" do
      let(:program_text) { <<~RUBY }
        $g = pick(true, 1)
        if $g.nil?
          b = $g
        else
          c = $g
        end
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :nil, c: :Int32 }) }
    end

    context "with an if whose condition negates an instance variable that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        if !@v
          b = @v
        else
          c = @v
        end
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :nil, c: :Int32 }) }
    end

    context "with an if whose condition negates the test of an instance variable for nil in parentheses" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        if !(@v.nil?)
          b = @v
        else
          c = @v
        end
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :nil }) }
    end

    context "with reads of an instance variable and a global variable after or-assignments to them" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        $g = pick(true, 1)
        @v ||= 2
        $g ||= 3
        b = @v
        c = $g
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :Int32 }) }
    end

    context "with a read of an instance variable after an or-assignment of a value that may be nil" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v ||= pick(true, 2)
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a return unless an instance variable has a value" do
      let(:program_text) { <<~RUBY }
        def value
          return 0 unless @v
          @v
        end
        @v = pick(true, 1)
        b = value
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable after a call of a C++ function that takes a number" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v = 3
        show(1)
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a method that reads its instance variable after it calls a C++ function that takes its object" do
      let(:program_text) { <<~RUBY }
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          Primitive.native_def :poke, function: :poke, returns: nil, parameters: { self: Pin }
          def put(value)
            @v = value
          end
          def value_after_poke
            return 0 unless @v
            poke
            @v
          end
        end
        pin = Pin.new
        pin.put(3)
        b = pin.value_after_poke
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after a C++ function takes an object of another class" do
      let(:program_text) { <<~RUBY }
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          Primitive.native_def :poke, function: :poke, returns: nil, parameters: { self: Pin }
        end
        pin = Pin.new
        @v = pick(true, 1)
        @v = 3
        pin.poke
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with reads of an instance variable and a global variable after a call of a method that assigns neither" do
      let(:program_text) { <<~RUBY }
        def note(n) = show(n)
        @v = pick(true, 1)
        $g = pick(true, 1)
        @v = 3
        $g = 4
        note(1)
        b = @v
        c = $g
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :Int32 }) }
    end

    context "with a read of an instance variable after a call of a method that assigns another instance variable" do
      let(:program_text) { <<~RUBY }
        def reset
          @w = nil
        end
        @v = pick(true, 1)
        @v = 3
        reset
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable after a call of a method whose callee assigns nil to it" do
      let(:program_text) { <<~RUBY }
        def outer = inner
        def inner
          @v = nil
        end
        @v = 3
        outer
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after a call on an object of another class that assigns its own" do
      let(:program_text) { <<~RUBY }
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Lamp
          def on
            @v = nil
          end
        end
        lamp = Lamp.new
        @v = pick(true, 1)
        @v = 3
        lamp.on
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable after a call on another object of the same class that assigns it" do
      let(:program_text) { <<~RUBY }
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Holder
          def put(value)
            @v = value
          end
          def clear
            @v = nil
          end
          def value_after(other)
            return 0 unless @v
            other.clear
            @v
          end
        end
        holder = Holder.new
        holder.put(3)
        b = holder.value_after(holder)
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with reads of variables after a call that creates an object whose initialize assigns the global one" do
      let(:program_text) { <<~RUBY }
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Logger
          def initialize
            $g = nil
          end
        end
        @v = pick(true, 1)
        @v = 3
        $g = 4
        Logger.new
        b = @v
        c = $g
      RUBY

      it { expect(variable_types.slice(:b, :c)).to eq({ b: :Int32, c: :Int32? }) }
    end

    context "with a read of an instance variable after a method yields to a block that assigns nothing" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v = 3
        twice { 1 }
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a block that reads an instance variable that the code around it assigned" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        @v = 3
        b = 5
        twice { b = @v }
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a block that reads an instance variable and then assigns nil to it" do
      let(:program_text) { <<~RUBY }
        @v = 3
        b = 5
        twice do
          b = @v
          @v = nil
        end
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a method that reads an instance variable after it yields to a block that assigns nothing" do
      let(:program_text) { <<~RUBY }
        def value
          return 0 unless @v
          yield
          @v
        end
        @v = pick(true, 1)
        b = value { 1 }
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a method that reads an instance variable after it yields to a block that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        def value
          return 0 unless @v
          yield
          @v
        end
        @v = pick(true, 1)
        b = value { @v = nil }
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end

    context "with a read of an instance variable after a call of a lambda that assigns nothing" do
      let(:program_text) { <<~RUBY }
        @v = pick(true, 1)
        action = -> { 1 }
        @v = 3
        action.call
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32) }
    end

    context "with a read of an instance variable after a call of a lambda that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        action = -> { @v = nil }
        @v = 3
        action.call
        b = @v
      RUBY

      it { expect(variable_types[:b]).to eq(:Int32?) }
    end
  end
end

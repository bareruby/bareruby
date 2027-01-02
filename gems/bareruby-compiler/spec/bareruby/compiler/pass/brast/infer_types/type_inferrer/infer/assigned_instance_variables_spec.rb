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
        def initialize; end
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Proc
        def call = Primitive.proc_call
      end
      class Exception
      end
      class StandardError < Exception
      end
      def twice
        yield
        yield
      end
    RUBY
    let(:targets) { nodes_of_kind(tree, :instance_variable_target) }
    let(:reads) { nodes_of_kind(tree, :instance_variable_read) }
    let(:storage_types) { targets.to_h { [it[:fields][:name], it[:fields][:type]] } }
    let(:read_types) { reads.to_h { [it[:fields][:name], it[:fields][:type]] } }

    context "with an initialize that assigns a parameter to an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
          end
          def step
            @count = @count + 1
          end
        end
        Counter.new(3).step
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
      it { expect(read_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that assigns an instance variable in both sides of an if" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            if start < 3
              @count = 1
            else
              @count = 2
            end
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that assigns an instance variable in one side of an if" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start if start < 3
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that returns before it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            return if start < 3
            @count = start
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that reads an instance variable before it assigns it" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            show(@count)
            @count = start
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that assigns a value that may be nil to an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = (start < 3 ? start : nil)
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that assigns an instance variable to which another method assigns nil" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
          end
          def clear
            @count = nil
          end
        end
        Counter.new(3).clear
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an instance variable that a method other than initialize assigns" do
      let(:program_text) { <<~RUBY }
        class Counter
          def start(count)
            @count = count
          end
        end
        Counter.new.start(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that assigns an instance variable in a block that a call may not run" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            twice { @count = start }
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that assigns an instance variable before a block that a call runs" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
            twice { @count + 1 }
          end
        end
        Counter.new(3)
      RUBY

      it { expect(read_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that makes a lambda that reads an instance variable before it assigns it" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            reader = -> { show(@count) }
            reader.call
            @count = start
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that makes a lambda after it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
            reader = -> { 1 }
            reader.call
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that calls a method of its object before it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            peek
            @count = start
          end
          def peek = show(@count)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that passes self to a method before it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            look(self)
            @count = start
          end
          def count = @count
        end
        def look(counter) = show(counter.count)
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that calls a method of its object after it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
            peek
          end
          def peek = show(@count)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with the initialize of an exception that a method raises" do
      let(:program_text) { <<~RUBY }
        class Boom < StandardError
          def initialize
            @code = 4
          end
        end
        def boom = Primitive.raise_exception(Boom)
        boom
      RUBY

      it { expect(storage_types[:@code]).to eq(:Int32) }
    end

    context "with an initialize that assigns the value of a block whose type a later round finds" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = yield(start)
          end
        end
        Counter.new(3) { |n| n + 1 }
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with instance variables of the top level and of a class itself" do
      let(:program_text) { <<~RUBY }
        class Counter
          @total = 1
        end
        @count = 3
      RUBY

      it { expect(storage_types).to eq({ :@total => :Int32?, :@count => :Int32? }) }
    end

    context "with an initialize of a class that a C++ function takes" do
      let(:program_text) { <<~RUBY }
        class Pin
          Primitive.native_def :level, function: :level, returns: Int, parameters: { self: Pin }
          def initialize(number)
            @number = number
          end
        end
        class Led < Pin
          def initialize(number)
            @number = number
            @level = 0
          end
        end
        Pin.new(3)
        Led.new(4)
      RUBY

      it { expect(storage_types).to eq({ :@number => :Int32?, :@level => :Int32 }) }
    end

    context "with an initialize of a class in a program whose C++ function takes any object" do
      let(:program_text) { <<~RUBY }
        class BasicObject
          Primitive.native_def :object_address, function: :address, returns: Int, parameters: { self: BasicObject }
        end
        class Counter
          def initialize(start)
            @count = start
          end
        end
        Counter.new(3).object_address
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that assigns a variable that a method of a class that a C++ function takes uses" do
      let(:program_text) { <<~RUBY }
        class Object
          Primitive.native_def :dump, function: :dump, returns: nil, parameters: { self: Object }
        end
        def tag = @tag
        class Counter
          def initialize(start)
            @count = start
            @tag = start
          end
        end
        Counter.new(3).tag
      RUBY

      it { expect(storage_types).to eq({ :@count => :Int32, :@tag => :Int32? }) }
    end

    context "with an initialize of a class that a C++ function returns" do
      let(:program_text) { <<~RUBY }
        class Pin
          def initialize(number)
            @number = number
          end
        end
        class Object
          Primitive.native_def :spare_pin, function: :spare_pin, returns: Pin, parameters: {}
        end
        Pin.new(3)
        spare_pin
      RUBY

      it { expect(storage_types[:@number]).to eq(:Int32?) }
    end

    context "with an initialize of a class that is around a class that a C++ function takes" do
      let(:program_text) { <<~RUBY }
        class Board
          class Pin
            Primitive.native_def :poke, function: :poke, returns: nil, parameters: { self: Board::Pin }
          end
          def initialize(size)
            @size = size
          end
        end
        Board.new(3)
        Board::Pin.new.poke
      RUBY

      it { expect(storage_types[:@size]).to eq(:Int32?) }
    end

    context "with an initialize of an exception that a C++ function raises" do
      let(:program_text) { <<~RUBY }
        class Fault < StandardError
          def initialize
            @code = 4
          end
        end
        class Object
          Primitive.native_def :probe, function: :probe, returns: Int, parameters: {}, raises: [Fault]
        end
        def fault = Primitive.raise_exception(Fault)
        probe
        fault
      RUBY

      it { expect(storage_types[:@code]).to eq(:Int32?) }
    end

    context "with an initialize that calls a method that reads no instance variable before it assigns one" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            check(start)
            @count = start
          end
          def check(start) = show(start)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that calls a method through self before it assigns an instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            self.check(start)
            @count = start
          end
          def check(start) = show(start)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that calls a method that reads one of the two instance variables it assigns later" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            peek
            @count = start
            @limit = start
          end
          def peek = show(@count)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types).to eq({ :@count => :Int32?, :@limit => :Int32 }) }
    end

    context "with an initialize that calls a method whose callee reads an instance variable it assigns later" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            outer
            @count = start
            @limit = start
          end
          def outer = inner
          def inner = show(@count)
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types).to eq({ :@count => :Int32?, :@limit => :Int32 }) }
    end

    context "with an initialize that calls a method that returns self before it assigns instance variables" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            me
            @count = start
            @limit = start
          end
          def me = self
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types).to eq({ :@count => :Int32?, :@limit => :Int32? }) }
    end

    context "with an initialize that calls an attribute reader before it assigns the instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          attr_reader :count
          def initialize(start)
            show(count)
            @count = start
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32?) }
    end

    context "with an initialize that makes a lambda that calls a method that reads no instance variable" do
      let(:program_text) { <<~RUBY }
        class Counter
          def initialize(start)
            @count = start
            reader = -> { show(1) }
            reader.call
          end
        end
        Counter.new(3)
      RUBY

      it { expect(storage_types[:@count]).to eq(:Int32) }
    end

    context "with an initialize that assigns an instance variable after the initialize of its superclass ran" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            @number = number
          end
        end
        class Child < Base
          def initialize(number, level)
            super(number)
            @level = level
          end
        end
        Child.new(3, 4)
      RUBY

      it { expect(storage_types).to eq({ :@number => :Int32, :@level => :Int32 }) }
    end

    context "with an initialize that assigns an instance variable before the initialize of its superclass reads it" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            show(@level)
            @number = number
          end
        end
        class Child < Base
          def initialize(number, level)
            @level = level
            super(number)
          end
        end
        Child.new(3, 4)
      RUBY

      it { expect(storage_types).to eq({ :@number => :Int32, :@level => :Int32 }) }
    end

    context "with an initialize of a superclass that calls a method that reads a variable assigned after it" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            @number = number
            peek
          end
          def peek = show(@number)
        end
        class Child < Base
          def initialize(number, level)
            super(number)
            @level = level
          end
          def peek = show(@level)
        end
        Child.new(3, 4)
      RUBY

      it { expect(storage_types).to eq({ :@number => :Int32, :@level => :Int32? }) }
    end

    context "with two initializes that call the initialize of their superclass after one of them assigned a variable" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            show(@level)
            @number = number
          end
        end
        class Child < Base
          def initialize(number, level)
            if number < 3
              @level = level
              super(number)
            else
              super(number)
              @level = level
            end
          end
        end
        Child.new(3, 4)
      RUBY

      it { expect(storage_types).to eq({ :@number => :Int32, :@level => :Int32? }) }
    end

    context "with a class that inherits the initialize of its superclass" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            @number = number
          end
        end
        class Child < Base
          def number = @number
        end
        Child.new(3).number
      RUBY

      it { expect(read_types[:@number]).to eq(:Int32) }
    end

    context "with an initialize that does not call the initialize of its superclass" do
      let(:program_text) { <<~RUBY }
        class Base
          def initialize(number)
            @number = number
          end
          def number = @number
        end
        class Child < Base
          def initialize(level)
            @level = level
          end
        end
        Child.new(3).number
      RUBY

      it { expect(read_types[:@number]).to eq(:nil) }
    end
  end
end

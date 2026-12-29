# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }

  let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
  let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }

  describe "#run" do
    subject(:dump) { described_class.new(bareruby_ast).run.result.dump }

    let(:fixtures_path) { "../../../../fixtures/bareruby/compiler/pass/brast/infer_types" }
    let(:fixtures) { File.expand_path(fixtures_path, __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with the definitions of BasicObject and Object" do
      let(:fixture) { "definitions_of_basic_object_and_object" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class with a superclass, an include and an extend in its body" do
      let(:fixture) { "class_with_superclass_include_and_extend" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class in the body of a module" do
      let(:fixture) { "class_in_body_of_module" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with undef_method of two names" do
      let(:fixture) { "undef_method_of_two_names" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method on a 32-bit and then on a 64-bit integer argument" do
      let(:fixture) { "calls_with_32_bit_and_then_64_bit_integer_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method on an integer, a float and a boolean argument" do
      let(:fixture) { "calls_with_integer_float_and_boolean_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method on an unsigned and then on a signed integer argument" do
      let(:fixture) { "calls_with_unsigned_and_then_signed_integer_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls on an integer and a float argument of a method that returns with return" do
      let(:fixture) { "calls_with_integer_and_float_argument_of_method_that_uses_return" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method from the top level and from the body of a class" do
      let(:fixture) { "calls_from_top_level_and_from_body_of_class" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call in the first body of a class of a singleton method that a later body of the class defines" do
      let(:fixture) { "call_of_singleton_method_that_later_body_of_class_defines" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call in the singleton class body of a class of a method of Class" do
      let(:fixture) { "call_in_singleton_class_body_of_class_of_method_of_class" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls in the singleton class bodies of a module and of a class with a superclass" do
      let(:fixture) { "calls_in_singleton_class_bodies_of_module_and_of_class_with_superclass" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method that omit, pass and pass nil to a parameter with a default value" do
      let(:fixture) { "calls_that_omit_pass_and_pass_nil_to_parameter_with_default_value" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls of a method with keyword parameters that pass the keywords in two orders and omit one" do
      let(:fixture) { "calls_that_pass_keywords_in_two_orders_and_omit_one" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call of a method that forwards a positional and a keyword argument with ... after a parameter" do
      let(:fixture) { "call_that_forwards_positional_and_keyword_argument_after_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls on an integer and a float argument of a method that forwards its arguments with ..." do
      let(:fixture) { "calls_with_integer_and_float_argument_of_method_that_forwards_arguments" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  # Long examples keep all checks for one input together so the compiler runs once per input.
  describe "#run read by to_tree" do
    include BrastTree

    subject(:pass) { described_class.new(bareruby_ast).run }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:tree) { pass.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }

    context "with a call that passes a block to a method whose block parameter has no name" do
      let(:source) { <<~RUBY }
        #{prelude}def f(&) = 1
        x = f { 2.5 }
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:block_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:x_definition) { variable_definitions.fetch(1) }

      it do
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with a method that yields in a default value and calls its block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def f(x = yield, &b) = b.call
        y = f { 2.5 }
      RUBY

      let(:f_method_scope) { children(statements.fetch(3), :body).fetch(0) }
      let(:x_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:y_definition) { variable_definitions.fetch(1) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(y_definition[:fields].fetch(:type)).to eq(:Float)
      end
    end

    context "with a method that passes its block on with & to a method that yields" do
      let(:source) { <<~RUBY }
        #{prelude}def g = yield
        def f(&) = g(&)
        x = f { 2.5 }
      RUBY

      let(:g_method_scope) { children(statements.fetch(2), :body).fetch(0) }
      let(:g_block_definition) { children(g_method_scope, :variables).fetch(2) }
      let(:yield_node) { children(g_method_scope, :body).fetch(0) }
      let(:f_method_scope) { children(statements.fetch(3), :body).fetch(0) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(g_call, :local_variable_read).fetch(0) }
      let(:block_node) { nodes_of_kind(statements.fetch(4), :block).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(1) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(g_block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(g_call[:fields].fetch(:type)).to eq(:Float)
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
      end
    end

    context "with a block that reads a variable set to nil later and goes through & to a method that returns it" do
      let(:source) { <<~RUBY }
        #{prelude}def g(&b) = b
        def f(&) = g(&)
        v = 1
        x = f { v }
        v = nil
      RUBY

      let(:block_node) { nodes_of_kind(statements.fetch(5), :block).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(block_node, :local_variable_read).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(2) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
      end
    end

    context "with blocks of different return types that go through super with & to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m(&) = super(&)
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with super that passes a block to a method that passes it on with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.g(&b) = b
          def self.m(&) = g(&)
        end
        class B < A
          def self.m
            v = 1
            x = super { v }
            v = nil
            x
          end
        end
        y = B.m
      RUBY

      let(:y_definition) { variable_definitions.fetch(1) }

      it { expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]") }
    end

    context "with blocks that a super without a block hands to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m = super
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:block_node) { nodes_of_kind(statements.fetch(5), :block).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(block_node, :local_variable_read).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with blocks that a super in a default value hands to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m(a = super()) = a
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with super that passes a block to a method whose super reaches a method that passes it on with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.g(&b) = b
          def self.m(&) = g(&)
        end
        class B < A
          def self.m = super
        end
        class C < B
          def self.m
            v = 1
            x = super { v }
            v = nil
            x
          end
        end
        y = C.m
      RUBY

      let(:y_definition) { variable_definitions.fetch(1) }

      it { expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]") }
    end

    context "with a super of a module that reaches a method that returns the block or one that yields" do
      let(:source) { <<~RUBY }
        #{prelude}module Keep
          def m(&b) = b
        end
        module Call
          def m = yield
        end
        module Inherit
          def m = super
        end
        class P
          include Keep
          include Inherit
          def self.new = Primitive.new_instance
        end
        class Q
          include Call
          include Inherit
          def self.new = Primitive.new_instance
        end
        v = 1
        x = P.new.m { v }
        y = Q.new.m { v }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with blocks that a super without a block hands to proc" do
      let(:source) { <<~RUBY }
        #{prelude}module Kernel
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Object
          include Kernel
        end
        class Proc
        end
        class A
          def proc = super
          def self.new = Primitive.new_instance
        end
        v = 1
        x = A.new.proc { v }
        y = A.new.proc { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with a yield in a method whose body defines a method with a super" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m
            def n = super
            yield
          end
        end
        v = 1
        x = B.m { v }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }

      it { expect(x_definition[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with || whose left side is an integer and whose right side is a float" do
      let(:source) { <<~RUBY }
        v = 1
        w = v || 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is false and whose right side is a float" do
      let(:source) { <<~RUBY }
        f = false && 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with || whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        g = true || 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        h = true && 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is a boolean and whose right side assigns an integer" do
      let(:source) { <<~RUBY }
        t = true
        t && (x = 1)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if whose result is discarded and whose branches give an integer and a float" do
      let(:source) { <<~RUBY }
        t = true
        if t then 1 else 2.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if false whose body assigns a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        if false then x = 1.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if whose condition is nil and whose branches give a float and an integer" do
      let(:source) { <<~RUBY }
        z = nil
        w = if z then 2.5 else 3 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an or-assignment of a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        x ||= 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a method that returns an integer and then a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        def k
          return 1
          return 2.5
        end
        k
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a child class that assigns a float to a class variable of its parent that holds an integer" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @@a = 1
        end
        class Bar < Foo
          def self.set(v) = (@@a = v)
        end
        Bar.set(2.5)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a local variable assigned a signed integer, an unsigned integer and a float" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
        end
        b = 1
        b = 1.byte
        b = 1.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an or-assignment of a float to an attribute whose reader returns an integer" do
      let(:source) { <<~RUBY }
        class Integer
          def x = 1
          def x=(v)
            v
          end
        end
        2.x ||= 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if on false && an assignment whose branches give a float and the assigned value" do
      let(:source) { <<~RUBY }
        if false && (z = true) then y = 2.5 else y = z end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if on true || an assignment whose branches give the assigned value and a float" do
      let(:source) { <<~RUBY }
        if true || (z = true) then y = z else y = 2.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a read of a constant whose candidates hold an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        X = 1
        class Foo
          X = 1.5
          def self.m = X
        end
        Foo.m
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an assignment of an integer to the constant of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Foo
        end
        Foo = 1
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a break of a float from a block of a method that returns an integer" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
        end
        v = 5.times { |i| break 1.5 if i == 2 }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a Proc that its calls pass an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = keep { |x| x }
        pr.call(1)
        pr.call(1.5)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a variable of Procs that take different numbers of parameters" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        m = keep { |a| a }
        m = keep { |a, b| a }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a variable of Procs that take keyword parameters of different names" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = proc { |k: 1| k }
        pr.call
        pr = proc { |j: 1| j }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an array literal of an integer and a float" do
      let(:source) { <<~RUBY }
        a = [1, 1.5]
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an array that holds itself" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        g = []
        g[0] = g
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with arrays that one copy of a method makes and that an integer and a float are written to" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        def mk = []
        a = mk
        b = mk
        a[0] = 1
        b[0] = 1.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a method that calls itself with a block that wraps what the yield gives in an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def ==(other) = true
          def -(other) = self
        end
        def walk(n) = n == 0 ? [] : walk(n - 1) { [yield] }
        walk(3) { 1 }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with native methods that name a class in a module by its name and by its paths" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        module Board
          class Led
            Primitive.native_def :on, function: :on, returns: nil, parameters: { self: Led }
            Primitive.native_def :off, function: :off, returns: nil, parameters: { self: Board::Led }
            Primitive.native_def :flip, function: :flip, returns: Led, parameters: { self: ::Board::Led, count: Int }
            def initialize = nil
          end
        end
        led = Board::Led.new
        led.on
        led.off
        led.flip(1)
      RUBY

      let(:rows) { nodes_of_kind(tree, :method_definition).select { it[:fields][:kind] == :native_def } }
      let(:variables) { rows.map { |row| children(children(row, :body).fetch(0), :variables) } }
      let(:row_types) { variables.map { |chain| chain.map { it[:fields][:type] } } }
      let(:callees) { statements.last(3).map { it[:fields][:callee] } }

      let(:expected_types) { [%i[Board::Led nil], %i[Board::Led nil], %i[Board::Led Int32 Board::Led]] }

      it { expect(row_types).to eq(expected_types) }
      it { expect(callees).to eq(rows.map { it[:id] }) }
    end

    context "with a native method that names a class of its superclass defined after it" do
      let(:source) { <<~RUBY }
        #{prelude}class Bus
        end
        class Wire < Bus
          Primitive.native_def :send, function: :send, returns: nil, parameters: { packet: Packet }
        end
        class Packet
        end
        class Bus
          class Packet
          end
        end
      RUBY

      let(:row) { nodes_of_kind(tree, :method_definition).fetch(0) }
      let(:packet) { children(children(row, :body).fetch(0), :variables).fetch(1) }

      it { expect(packet[:fields].fetch(:type)).to eq(:"Bus::Packet") }
    end

    context "with a native method that a method of the same name replaces" do
      let(:source) { <<~RUBY }
        #{prelude}class Pin
          Primitive.native_def :level, function: :level, returns: Int?, parameters: { self: Pin, mask: Byte, count: Int }
          def level(mask, count) = count
        end
      RUBY

      let(:row) { nodes_of_kind(tree, :method_definition).fetch(0) }
      let(:row_variables) { children(children(row, :body).fetch(0), :variables) }

      it { expect(row_variables.map { it[:fields][:type] }).to eq(%i[Pin UInt8 Int32 Int32?]) }
    end

    context "with reads of the ends of ranges with both ends, without an end and without a beginning" do
      let(:source) { <<~RUBY }
        #{prelude}class Range
          attr_reader :begin, :end
          def exclude_end? = @exclude_end
          def other = @other
        end
        a = 1..2.5
        a.begin
        a.end
        a.exclude_end?
        a.other
        b = (1...)
        b.end
        c = ..3
        c.begin
      RUBY
      let(:reads) { nodes_of_kind(tree, :instance_variable_read).map { it.fetch(:fields).slice(:name, :type) } }
      let(:calls) { nodes_of_kind(tree, :call).map { it.fetch(:fields).slice(:name, :type) } }

      it do
        expect(reads).to contain_exactly(
          { name: :@begin, type: :Int32 }, { name: :@end, type: :Float }, { name: :@exclude_end, type: :Bool },
          { name: :@other, type: :nil }, { name: :@end, type: :nil }, { name: :@begin, type: :nil }
        )
      end

      it do
        expect(calls).to contain_exactly(
          { name: :begin, type: :Int32 }, { name: :end, type: :Float }, { name: :exclude_end?, type: :Bool },
          { name: :other, type: :nil }, { name: :end, type: :nil }, { name: :begin, type: :nil }
        )
      end
    end
  end
end

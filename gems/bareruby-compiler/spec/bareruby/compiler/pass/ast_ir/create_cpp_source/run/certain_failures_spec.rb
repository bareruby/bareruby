# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:files) { described_class.new(bareruby_ast).run.result }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(converted_ast).run.result }

    context "with a call of a method that is not defined" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a call of a method that the class of its receiver does not define" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        5.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method in a method that a statement reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def outer
          missing
        end
        def inner = missing
        outer
        inner
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method after ways that return, break and never run" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def late(c)
          return 1 if c
          while c
            break
            unknown
          end
          unknown if false
          nil && unknown
          5 || unknown
          missing
        end
        late(true)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'missing' accepts this call") }
    end

    context "with an operator whose native definitions do not take the type of its argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          Primitive.native_def("+", { function: "add", parameters: { self: Int, other: Int }, returns: Int })
        end
        1 + 2
        1 + nil
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of '+' accepts this call") }
    end

    context "with a call of a method that neither the class of its receiver nor NilClass defines" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def maybe(c) = c ? 1 : nil
        a = maybe(true)
        a.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a safe navigation call of an undefined method on a receiver that is never nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        5&.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no definition of 'missing' accepts this call") }
    end

    context "with an ensure that calls an undefined method after a rescue that no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        begin
          1
        rescue
          unknown
        ensure
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:10: no definition of 'missing' accepts this call") }
    end

    context "with a rescue that an exception reaches and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        begin
          raise RuntimeError, "a"
          unknown
        rescue RuntimeError
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:17: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method after a begin whose ways all return or raise" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        def ended
          begin
            raise RuntimeError, "a"
          rescue RuntimeError
            return 1
          end
          unknown
        end
        ended
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:22: no definition of 'missing' accepts this call") }
    end

    context "with a call that passes fewer arguments than the method requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b) = 1
        pair(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 2)") }
    end

    context "with a call that passes more arguments than a method with default values takes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b = 1) = 1
        pair(1, 2, 3)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 3, expected 1..2)") }
    end

    context "with a call that lacks a required keyword" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k:) = 1
        key
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: missing keyword: :k") }
    end

    context "with a call that lacks two required keywords" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def keys(k:, l:, m: 1) = 1
        keys
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: missing keywords: :k, :l") }
    end

    context "with a call that passes a keyword that the method does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k: 1) = 1
        key(k: 1, z: 2)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: unknown keyword: :z") }
    end

    context "with a call that passes two keywords that the method does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k: 1) = 1
        key(z: 2, y: 3)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: unknown keywords: :z, :y") }
    end

    context "with a call that a method that forwards its arguments passes on" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b) = 1
        def forward(...) = pair(...)
        forward(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 2)") }
    end

    context "with a call that passes too few arguments before the parameters of a method that forwards the rest" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def one(a) = 1
        def forward(a, ...) = one(...)
        forward
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: wrong number of arguments (given 0, expected 1+)") }
    end

    context "with a call that passes a block to a method that does not take its arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one(1) { missing }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 0)") }
    end

    context "with a read of a constant that nothing assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        Nope
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with a read of a constant that the class before it does not have" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
        end
        Memo::Nope
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: cannot resolve constant Nope") }
    end

    context "with a read of a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with an assignment to a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X = 2
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with an ||= to a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X ||= 2
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with a read of a class variable that nothing assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          def self.get = @@value
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: uninitialized class variable @@value") }
    end

    context "with an &&= to a class variable that nothing else assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          @@value &&= 1
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: uninitialized class variable @@value") }
    end

    context "with an assignment to a class variable at the top level" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        @@value = 1
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: class variable access from toplevel") }
    end

    context "with an ||= to a class variable at the top level" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        @@value ||= 1
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: class variable access from toplevel") }
    end

    context "with a super that no superclass answers" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          def self.get
            super
          end
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no superclass method for super accepts this call") }
    end

    context "with a super that passes fewer arguments than the superclass requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get(a) = a
        end
        class Memo < Base
          def self.get = super
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: wrong number of arguments (given 0, expected 1)") }
    end

    context "with a super that lacks a keyword that the superclass requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get(k:) = k
        end
        class Memo < Base
          def self.get
            super
          end
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:10: missing keyword: :k") }
    end

    context "with a method that a super calls and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get = missing
        end
        class Memo < Base
          def self.get = super
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a new of a class that has no initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
        end
        Memo.new
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'initialize' accepts this call") }
    end

    context "with a new that passes more arguments than initialize takes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize = nil
        end
        Memo.new(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 0)") }
    end

    context "with an initialize that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize = missing
        end
        Memo.new
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'missing' accepts this call") }
    end

    context "with a yield in a method that a call passes no block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no block given (yield)") }
    end

    context "with a block that a yield passes too few keywords" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one { |k:| k }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: missing keyword: :k") }
    end

    context "with a block that a yield passes fewer arguments than it takes and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one do |a|
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a block that no yield runs and an undefined method after it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def never(&block) = 1
        never { unknown }
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a call of a lambda that takes more arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = lambda { |a| a }
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: wrong number of arguments (given 0, expected 1)") }
    end

    context "with a call of a Proc whose block calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = proc do
          missing
        end
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:12: no definition of 'missing' accepts this call") }
    end

    context "with a break in the block of a Proc" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = proc do
          break
        end
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:12: break from proc-closure") }
    end

    context "with a Proc whose block is never called and an undefined method after it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        one = proc { unknown }
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'missing' accepts this call") }
    end

    context "with a Proc that no call runs passed to an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        one = proc { |x| x }
        missing(one)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'missing' accepts this call") }
    end

    context "with a call of a Proc whose block never returns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def endless = endless
        one = proc { endless }
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: cannot determine the return type of 'call'") }
    end

    context "with a proc without a block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        proc
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a lambda without a block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        lambda
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a lambda that receives a block argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        def pass(&block) = lambda(&block)
        pass { 1 }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: the lambda method requires a literal block") }
    end

    context "with a proc that receives nil as its block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        proc(&nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a method that only calls itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = endless
        endless
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot determine the return type of 'endless'") }
    end

    context "with an operator on the value of a method that only calls itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = 1 + endless
        endless
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot determine the return type of 'endless'") }
    end

    context "with a method that only calls itself and an undefined method after its call" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = endless
        endless
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with calls of native methods that do not take their receiver" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :next, function: :next, returns: Int, parameters: { self: Int }
          Primitive.native_def :zero, function: :zero, returns: Int, parameters: {}
          Primitive.native_def :pick, function: :pick, returns: Int, parameters: { other: Int }
        end
        a = 1
        b = a.zero
        c = a.next.zero
        d = a.next.pick(a.next)
        a.next.pick(b.next)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            int32_t a_2{};
            int32_t b_3{};
            int32_t c_4{};
            int32_t d_5{};
            int32_t arg_6{};
            int32_t arg_7{};
            a_2 = 1;
            b_3 = ::BareRuby::Integer::zero();
            c_4 = (::BareRuby::Integer::next(a_2), ::BareRuby::Integer::zero());
            d_5 = (::BareRuby::Integer::next(a_2), arg_6 = ::BareRuby::Integer::next(a_2), \
        ::BareRuby::Integer::pick(arg_6));
            (::BareRuby::Integer::next(a_2), arg_7 = ::BareRuby::Integer::next(b_3), ::BareRuby::Integer::pick(arg_7));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an operator that NilClass does not define on a variable in the falsy side of an if that reads it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        end
        t = true
        a = (t ? 1 : nil)
        if a
          a + 1
        else
          a + 2
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of '+' accepts this call") }
    end
  end
end

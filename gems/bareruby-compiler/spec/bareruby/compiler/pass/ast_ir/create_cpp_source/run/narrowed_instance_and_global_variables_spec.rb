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
        def initialize; end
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
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class NoMethodError < StandardError
      end
      def pick(chosen, value) = chosen ? value : nil
      def twice
        yield
        yield
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with a method that adds to an instance variable it tested and an or-assignment to a global variable" do
      let(:program_text) { <<~RUBY }
        class Box
          def put(value)
            @value = value
          end
          def next_value
            if @value
              @value + 1
            else
              0
            end
          end
        end
        box = Box.new
        show(box.next_value)
        box.put(4)
        show(box.next_value)
        $count = pick(false, 1)
        $count ||= 2
        show($count + 1)
      RUBY

      it { is_expected.to eq("0\n5\n3\n") }
    end

    context "with methods that call an instance variable they tested twice, and after a method assigned nil to it" do
      let(:program_text) { <<~RUBY }
        class Lamp
          def initialize(pin)
            @pin = pin
          end
          def on = show(@pin)
          def off = show(@pin + 100)
        end
        class Panel
          def attach(lamp)
            @lamp = lamp
          end
          def detach
            @lamp = nil
          end
          def blink
            return if @lamp.nil?
            @lamp.on
            @lamp.off
          end
          def blink_and_detach
            return if @lamp.nil?
            @lamp.on
            detach
            @lamp.off
          end
        end
        panel = Panel.new
        panel.blink
        panel.attach(Lamp.new(5))
        panel.blink
        begin
          panel.blink_and_detach
        rescue NoMethodError
          show(99)
        end
      RUBY

      it { is_expected.to eq("5\n105\n5\n99\n") }
    end

    context "with methods that read an instance variable after a call on an object of their class and in a block" do
      let(:program_text) { <<~RUBY }
        class Holder
          def put(value)
            @value = value
          end
          def clear
            @value = nil
          end
          def value_after(other)
            return 0 unless @value
            other.clear
            @value || 7
          end
          def sum_twice
            return 0 unless @value
            total = 0
            twice { total = total + @value }
            total
          end
        end
        a = Holder.new
        b = Holder.new
        a.put(3)
        b.put(4)
        show(a.value_after(b))
        show(a.value_after(a))
        show(b.sum_twice)
        b.put(5)
        show(b.sum_twice)
      RUBY

      it { is_expected.to eq("3\n7\n0\n10\n") }
    end

    context "with a method that reads a global variable it tested after a block that assigns nil to it" do
      let(:program_text) { <<~RUBY }
        def each_step
          yield 1
          yield 2
        end
        def over?(n)
          return false unless $limit
          each_step { |step| $limit = nil if step == n }
          $limit ? false : true
        end
        $limit = pick(true, 10)
        show(over?(3) ? 1 : 0)
        show(over?(2) ? 1 : 0)
        show(over?(1) ? 1 : 0)
      RUBY

      it { is_expected.to eq("0\n1\n0\n") }
    end
  end
end

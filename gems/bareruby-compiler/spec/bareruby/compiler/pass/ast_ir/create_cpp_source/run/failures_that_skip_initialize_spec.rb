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
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
        def initialize(message = nil)
          @message = message || 7
        end
        def prepared = @message || 0
      end
      class StandardError < Exception
      end
      class ArgumentError < StandardError
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class TypeError < StandardError
      end
      class Boom < StandardError
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
    CPP

    context "with reads and calls that fail when NameError defines an initialize" do
      let(:program_text) { <<~RUBY }
        class NameError
          attr_reader :code
          def initialize(message = nil)
            show(100)
            @code = 5
          end
        end
        class Integer
          def half = 1
        end
        class Pin
          def self.level = @@level
          def self.level=(value)
            @@level = value
          end
        end
        def constant
          LIMIT
        rescue NameError => e
          e.code || 2
        end
        def class_variable
          Pin.level
        rescue NameError => e
          e.code || 3
        end
        def called(value)
          value.half
        rescue NoMethodError => e
          e.code || 4
        end
        def added(value)
          value + 1
        rescue NoMethodError => e
          e.code || 6
        end
        show(constant)
        show(class_variable)
        show(called(true ? nil : 0))
        show(added(true ? nil : 0))
        begin
          LIMIT &&= 8
        rescue NameError => e
          show(e.code || 9)
        end
        LIMIT = 8
        Pin.level = 10
        show(constant)
        show(class_variable)
      RUBY

      it { is_expected.to eq("2\n3\n4\n6\n9\n8\n10\n") }
    end

    context "with a constant read and raises of the same classes" do
      let(:program_text) { <<~RUBY }
        class NameError
          attr_reader :code
          def initialize(message = nil)
            super
            @code = 5
          end
        end
        def failed(kind)
          Primitive.raise_exception(NameError) if kind == 0
          Primitive.raise_exception(NoMethodError) if kind == 1
          LIMIT
        rescue NameError => e
          e.code || 2
        end
        show(failed(0))
        show(failed(1))
        show(failed(2))
        LIMIT = 8
        show(failed(2))
      RUBY

      it { is_expected.to eq("5\n5\n2\n8\n") }
    end

    context "with a call for nil when the initialize of NoMethodError takes a required argument" do
      let(:program_text) { <<~RUBY }
        class NoMethodError
          attr_reader :code
          def initialize(code)
            @code = code
          end
        end
        class Integer
          def half = 1
        end
        def called(value)
          value.half
        rescue NoMethodError => e
          e.code || 2
        end
        def raised
          Primitive.raise_exception(NoMethodError.new(3))
        rescue NoMethodError => e
          e.code || 4
        end
        show(called(true ? nil : 0))
        show(called(true ? 0 : nil))
        show(raised)
      RUBY

      it { is_expected.to eq("2\n1\n3\n") }
    end

    context "with a constant read when the initialize of NameError raises" do
      let(:program_text) { <<~RUBY }
        class NameError
          def initialize(message = nil) = Primitive.raise_exception(Boom)
        end
        def failed(raising)
          Primitive.raise_exception(NameError) if raising
          LIMIT
        rescue Boom
          1
        rescue NameError
          2
        end
        show(failed(true))
        show(failed(false))
        LIMIT = 3
        show(failed(false))
      RUBY

      it { is_expected.to eq("1\n2\n3\n") }
    end

    context "with a constant read when StandardError and an included module define an initialize" do
      let(:program_text) { <<~RUBY }
        module Coded
          def initialize(message = nil)
            show(100)
            super
          end
        end
        class StandardError
          attr_reader :code
          def initialize(message = nil)
            show(200)
            @code = 5
          end
        end
        class NameError
          include Coded
        end
        def read
          LIMIT
        rescue NameError => e
          e.code || 2
        end
        show(read)
        LIMIT = 3
        show(read)
      RUBY

      it { is_expected.to eq("2\n3\n") }
    end

    context "with an operation that raises a NoMethodError because TypeError undefines initialize" do
      let(:program_text) { <<~RUBY }
        class TypeError
          undef_method :initialize
        end
        class NoMethodError
          attr_reader :code
          def initialize(message = nil)
            @code = 5
          end
        end
        def added(value)
          1 + value
        rescue NoMethodError => e
          e.code || 2
        end
        show(added(true ? nil : 0))
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a method of the exception that assigns an instance variable after a constant read" do
      let(:program_text) { <<~RUBY }
        class NameError
          def initialize(message = nil)
            @count = 5
          end
          def add = @count = (@count || 0) + 1
        end
        def read
          LIMIT
        rescue NameError => e
          e.add
          e.add
        end
        show(read)
        LIMIT = 3
      RUBY

      it { is_expected.to eq("2\n") }
    end

    context "with a constant read when NameError defines or undefines initialize and Exception prepares a message" do
      let(:program_text) { <<~RUBY }
        class NameError
          #{definition}
        end
        def read
          LIMIT
        rescue NameError => e
          e.prepared
        end
        show(read)
        LIMIT = 3
      RUBY

      context "when NameError defines initialize" do
        let(:definition) { "def initialize(message = nil) = nil" }

        it { is_expected.to eq("7\n") }
      end

      context "when NameError undefines initialize" do
        let(:definition) { "undef_method :initialize" }

        it { is_expected.to eq("7\n") }
      end
    end

    context "with a constant read when the initialize of Exception takes a required argument" do
      let(:program_text) { <<~RUBY }
        class Exception
          attr_reader :code
          def initialize(code)
            @code = code
          end
        end
        def read
          LIMIT
        rescue NameError => e
          e.code || 2
        end
        show(read)
        LIMIT = 3
      RUBY

      it { is_expected.to eq("2\n") }
    end
  end
end

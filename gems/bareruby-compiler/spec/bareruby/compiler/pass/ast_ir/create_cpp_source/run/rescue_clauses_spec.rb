# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:main_source) { files.fetch("main.cpp") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/rescue_clauses", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with begins whose rescue clauses no exception reaches" do
      let(:fixture) { "begins_whose_rescue_clauses_no_exception_reaches" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a rescue clause that names an undefined constant and that an exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Nope
          1
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:17: cannot resolve constant Nope") }
    end

    context "with a rescue clause that names an integer and that an exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
        end
        class Two < StandardError
          def initialize(a, b) = nil
        end
        begin
          Primitive.raise_exception(Foo)
        rescue 1
          1
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:17: class or module required for rescue clause") }
    end

    context "with a rescue clause that names an undefined constant and that no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        begin
          1
        rescue Nope
          2
        end
      RUBY

      it { expect { files }.not_to raise_error }
    end

    context "with exceptions that rescue clauses take by their class and by a superclass" do
      let(:fixture) { "exceptions_taken_by_class_and_by_superclass" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 0\n4 0\n5 0\n") }
    end

    context "with an else clause after rescue clauses that give a value and that return" do
      let(:fixture) { "else_clause_that_gives_value_and_returns" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6 0\n4 0\n7 0\n") }
    end

    context "with an else clause whose exception a begin around it takes" do
      let(:fixture) { "else_clause_whose_exception_begin_around_it_takes" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n9 0\n") }
    end

    context "with an exception whose initialize creates an instance and that goes through a method" do
      let(:fixture) { "exception_whose_initialize_creates_instance" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6 0\n6 0\n") }
    end

    context "with an else clause after statements that always return" do
      let(:fixture) { "else_clause_after_statements_that_always_return" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 0\n4 0\n") }
    end

    context "with an exception variable that has a value before the begin" do
      let(:fixture) { "exception_variable_that_has_value_before_begin" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 4\n") }
    end

    context "with rescue clauses that leave with return, break and next" do
      let(:fixture) { "rescue_clauses_that_leave_with_return_break_and_next" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n4 0\n8 0\n9 0\n") }
    end

    context "with a return from the program and a break from a block in rescue clauses" do
      let(:fixture) { "return_from_program_and_break_from_block_in_rescue_clauses" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n5 4\n") }
    end

    context "with strings that begins and the body of an if store in an exception raised after them" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Boom < StandardError
          def initialize
            @code = 4
          end
          def code = @code || 0
        end
        class Module
        end
        class Class < Module
          def new(...) = Primitive.new_instance(...)
        end
        class String
          def to_s = self
        end
        class SensorError < StandardError
          def initialize
            @detail = nil
          end
          def detail=(value)
            @detail = value
          end
        end
        def read(name, a, b)
          error = SensorError.new
          show(1)
          begin
            error.detail = "detail \#{name}"
            Primitive.raise_exception(Boom) if a
          rescue Boom
            show(2)
          end
          show(3)
          if a
            other = Boom.new
            error.detail = "other \#{name}"
            Primitive.raise_exception(other) if b
            show(4)
          end
          show(5)
          Primitive.raise_exception(error)
        end
        begin
          read("a", true, false)
        rescue SensorError
          show(6)
        end
        show(7)
        def retried(name)
          error = SensorError.new
          first = true
          begin
            show(8)
            error.detail = "detail \#{name}"
            Primitive.raise_exception(Boom) if first
          rescue Boom
            first = false
            retry
          end
          show(9)
          Primitive.raise_exception(error)
        end
        begin
          retried("a")
        rescue SensorError
          show(10)
        end
        def once = yield
        def ended(name)
          error = SensorError.new
          once do
            begin
              error.detail = "detail \#{name}"
              Primitive.raise_exception(Boom)
            ensure
              break
            end
          end
          show(11)
          Primitive.raise_exception(error)
        end
        begin
          ended("a")
        rescue SensorError
          show(12)
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 64
        2 76
        3 76
        4 87
        5 87
        6 87
        7 0
        8 40
        8 72
        9 48
        10 48
        11 52
        12 52
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with begins that raise in arguments, conditions and operands" do
      let(:fixture) { "begins_that_raise_in_arguments_conditions_and_operands" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n4 0\n5 0\n6 0\n4 0\n") }
    end

    context "with a return of the program whose value raises" do
      let(:fixture) { "return_of_program_whose_value_raises" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 4\n5 0\n") }
    end

    context "with a rescue clause that takes the exception that initialize always raises" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Exception
        end
        class Broken
          def initialize(n)
            show(n)
            Primitive.raise_exception(Exception)
          end
          def value = 4
        end
        def try(n)
          broken = Broken.new(n)
          broken.value
        rescue Exception
          2
        end
        show(try(1))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n") }
    end

    context "with rescue clauses that return nil" do
      let(:fixture) { "rescue_clauses_that_return_nil" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n") }
    end
  end
end

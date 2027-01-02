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
    let(:fixtures) { File.expand_path("#{fixtures_path}/ensure_clauses", __dir__) }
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

    context "with an ensure clause that reads the variable its begin is assigned to" do
      let(:fixture) { "ensure_clause_that_reads_variable_its_begin_is_assigned_to" }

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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("0 0\n1 0\n0 4\n2 4\n3 0\n") }
    end

    context "with ensure clauses that follow rescue and else clauses" do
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
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def run(a, b)
          begin
            fail_with(a)
            show(1)
          rescue Boom
            show(2)
            Primitive.raise_exception if b
          else
            show(3)
            fail_with(b)
          ensure
            show(4)
          end
          show(5)
        end
        def call(a, b)
          run(a, b)
        rescue Boom
          show(6)
        end
        call(false, false)
        call(false, true)
        call(true, false)
        call(true, true)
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
        1 0
        3 0
        4 0
        5 0
        1 0
        3 0
        4 4
        6 4
        2 4
        4 4
        5 0
        2 4
        4 4
        6 4
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with ensure clauses that exceptions of two classes and of a caller go through" do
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
        class Bang < StandardError
        end
        def run(a, b)
          Primitive.raise_exception(Boom) if a
          Primitive.raise_exception(Bang) if b
        ensure
          show(1)
        end
        def again
          Primitive.raise_exception
        ensure
          show(2)
        end
        def call(a, b)
          run(a, b)
        rescue Boom
          show(3)
          again
        rescue Bang
          show(4)
          again
        end
        call(false, false)
        begin
          call(true, false)
        rescue Boom
          show(5)
        end
        begin
          call(false, true)
        rescue Bang
          show(6)
        end
        show(7)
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
        1 0
        1 4
        3 4
        2 4
        5 4
        1 1
        4 1
        2 1
        6 1
        7 0
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an ensure clause that does nothing" do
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
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def run(a)
          fail_with(a)
        ensure
          nil
        end
        show(run(false))
        begin
          run(true)
        rescue Boom
          show(2)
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

      it { expect(files.fetch("main.cpp").scan("throw;")).to be_empty }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n2 4\n") }
    end

    context "with a return through two ensure clauses that write the returned variable" do
      let(:fixture) { "return_through_two_ensure_clauses" }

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
        3 0
        5 0
        1 0
        2 0
        3 0
        4 0
        5 0
        3 0
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with breaks, nexts and a return of loops and blocks through ensure clauses" do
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
        def repeated
          first = true
          x = while true
            begin
              if first
                first = false
                next
              end
              break 6
            ensure
              show(7)
            end
          end
          x || 0
        end
        show(repeated)
        def twice
          yield
          yield
        ensure
          show(8)
        end
        y = twice do
          begin
            break 9
          ensure
            show(10)
          end
        end
        show(y || 0)
        def skipped(a)
          twice do
            begin
              next if a
              show(11)
            ensure
              show(12)
            end
          end
        end
        skipped(true)
        skipped(false)
        def left
          twice do
            return 13
          end
        end
        show(left)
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
        7 0
        7 0
        6 0
        10 0
        8 0
        9 0
        12 0
        12 0
        8 0
        11 0
        12 0
        11 0
        12 0
        8 0
        8 0
        13 0
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a return and a break in a rescue clause through its ensure clause" do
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
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def rescued(a)
          while true
            begin
              fail_with(true)
            rescue Boom => e
              return e.code if a
              break
            ensure
              show(1)
            end
          end
          2
        end
        show(rescued(true))
        show(rescued(false))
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

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 4\n4 0\n1 4\n2 0\n") }
    end

    context "with a return of the program through an ensure clause" do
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
        c = true
        begin
          show(1)
          return if c
          show(2)
        ensure
          show(3)
        end
        show(4)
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

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n3 0\n") }
    end

    context "with a return, a break and a next of ensure clauses that end an exception" do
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
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def replaced(a)
          begin
            return fail_with(a)
          ensure
            show(2)
            return 3
          end
        end
        show(replaced(false))
        show(replaced(true))
        def ended(a)
          while true
            begin
              fail_with(a)
              return 4
            ensure
              break if a
            end
          end
          5
        end
        show(ended(false))
        show(ended(true))
        def repeated
          first = true
          while true
            begin
              show(6)
              fail_with(first)
              break
            ensure
              if first
                first = false
                next
              end
            end
          end
          7
        end
        show(repeated)
        def rescued
          begin
            fail_with(true)
          rescue Boom => e
            return e.code
          ensure
            return 8
          end
        end
        show(rescued)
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
        2 0
        3 0
        2 4
        3 0
        4 0
        5 0
        6 0
        6 0
        7 0
        8 0
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with retries of a begin with else and ensure clauses, through an ensure clause and in a value" do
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
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def tried
          first = true
          begin
            show(1)
            fail_with(first)
            show(2)
          rescue Boom
            first = false
            retry
          else
            show(3)
          ensure
            show(4)
          end
          5
        end
        show(tried)
        def nested
          first = true
          x = begin
            fail_with(first)
            6
          rescue Boom
            begin
              first = false
              retry
            ensure
              show(7)
            end
          end
          x || 0
        end
        show(nested)
        def chosen
          first = true
          begin
            fail_with(true)
          rescue Boom => e
            if first
              first = false
              first || retry
            end
            e.code
          end
        end
        show(chosen)
        def many
          while true
            a = true
            b = true
            begin
              fail_with(a)
              fail_with(b)
              return 8
            rescue Boom
              b = false unless a
              a = false
              retry
            end
          end
        end
        show(many)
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
        1 0
        1 0
        2 0
        3 0
        4 0
        5 0
        7 4
        6 0
        4 0
        8 0
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end
  end
end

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

    context "with an ensure clause that reads the variable its begin is assigned to" do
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
          x = 0
          x = begin
            fail_with(a)
          ensure
            show(x)
          end
          x
        end
        show(run(false))
        begin
          run(true)
        rescue Boom
          show(2)
        end
        show(3)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct Object {};
        struct Boom_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        int32_t initialize_2(::BareRuby::aot::Boom_1*);
        int32_t fail_with_3(::BareRuby::aot::Object*, bool);
        int32_t run_4(::BareRuby::aot::Object*, bool);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
          return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t fail_with_3(::BareRuby::aot::Object* self_6, bool a_7) {
          if (a_7) {
            ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_2(region_8);
            throw region_8;
          }
          return 1;
        }
        int32_t run_4(::BareRuby::aot::Object* self_9, bool a_10) {
          int32_t x_11{};
          int32_t value_12{};
          x_11 = 0;
          {
            try {
              value_12 = ::BareRuby::aot::fail_with_3(self_9, a_10);
            } catch (::BareRuby::aot::Boom_1* exception_13) {
              ::BareRuby::Handling handling_14{exception_13};
              ::BareRuby::Object::show(x_11);
              throw;
            }
            {
              ::BareRuby::Object::show(x_11);
            }
            x_11 = value_12;
          }
          return x_11;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_15{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::run_4(self_15, false));
              {
                const std::size_t top_18 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::run_4(self_15, true);
                } catch (::BareRuby::aot::Boom_1* exception_16) {
                  ::BareRuby::Handling handling_17{exception_16};
                  ::BareRuby::Object::show(2);
                  ::BareRuby::exception_top = top_18;
                }
              }
              ::BareRuby::Object::show(3);
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("0 0\n1 0\n0 8\n2 8\n3 0\n") }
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
        4 8
        6 8
        2 8
        4 8
        5 0
        2 8
        4 8
        6 8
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
        1 8
        3 8
        2 8
        5 8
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n2 8\n") }
    end

    context "with a return through two ensure clauses that write the returned variable" do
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
        def returned(a)
          x = 1
          begin
            begin
              return x if a
              show(2)
            ensure
              x = 3
              show(x)
            end
            show(4)
          ensure
            show(5)
          end
          x
        end
        show(returned(true))
        show(returned(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t returned_1(::BareRuby::aot::Object*, bool);
        int32_t returned_1(::BareRuby::aot::Object* self_2, bool a_3) {
          int32_t x_4{};
          int32_t value_5{};
          x_4 = 1;
          {
            {
              {
                {
                  if (a_3) {
                    value_5 = x_4;
                    goto leave_6;
                  }
                  ::BareRuby::Object::show(2);
                }
                {
                  x_4 = 3;
                  ::BareRuby::Object::show(x_4);
                }
                goto end_1;
                leave_6: {
                  x_4 = 3;
                  ::BareRuby::Object::show(x_4);
                  goto leave_7;
                }
                end_1:;
              }
              ::BareRuby::Object::show(4);
            }
            {
              ::BareRuby::Object::show(5);
            }
            goto end_2;
            leave_7: {
              ::BareRuby::Object::show(5);
              return value_5;
            }
            end_2:;
          }
          return x_4;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            ::BareRuby::Object::show(::BareRuby::aot::returned_1(self_8, true));
            ::BareRuby::Object::show(::BareRuby::aot::returned_1(self_8, false));
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 8\n4 0\n1 8\n2 0\n") }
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
        2 8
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
        7 8
        6 0
        4 0
        8 0
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end
  end
end

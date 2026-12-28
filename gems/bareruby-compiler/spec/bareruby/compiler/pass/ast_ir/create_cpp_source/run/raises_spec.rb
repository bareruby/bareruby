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

    context "with a raise of a value that is not an exception" do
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
        Primitive.raise_exception(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: exception class/object expected") }
    end

    context "with a raise of an integer or nil" do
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
        c = true
        Primitive.raise_exception(c ? 1 : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:16: exception class/object expected") }
    end

    context "with a raise with a message that initialize does not take" do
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
        Primitive.raise_exception(Foo, "m")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: wrong number of arguments (given 1, expected 0)") }
    end

    context "with a raise of a class whose initialize takes two arguments" do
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
        Primitive.raise_exception(Two)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: wrong number of arguments (given 0, expected 2)") }
    end

    context "with a raise with a string that a native initialize does not take" do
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
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        Primitive.raise_exception(Code, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with nil that a native initialize does not take" do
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
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        Primitive.raise_exception(Code, nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with a message that may be nil and that a native initialize does not take" do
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
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(Code, c ? "a" : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that may be nil with a string that a native initialize does not take" do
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
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        c = true
        Primitive.raise_exception(c ? Code : nil, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a string that the native initialize of RuntimeError does not take" do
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
        class Code < StandardError
          Primitive.native_def :initialize, function: :initialize, returns: nil, parameters: { value: Int }
        end
        class RuntimeError < Code
        end
        Primitive.raise_exception("a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that undefines initialize" do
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
          undef_method :initialize
        end
        Primitive.raise_exception(Foo)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise with a message of a class that undefines initialize" do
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
          undef_method :initialize
        end
        Primitive.raise_exception(Foo, "a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class whose superclass undefines initialize" do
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
          undef_method :initialize
        end
        class Bar < Foo
        end
        Primitive.raise_exception(Bar)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:15: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that may be nil and that undefines initialize" do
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
          undef_method :initialize
        end
        c = true
        Primitive.raise_exception(c ? Foo : nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a string in a program whose RuntimeError undefines initialize" do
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
        class RuntimeError < StandardError
          undef_method :initialize
        end
        Primitive.raise_exception("a")
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:13: no definition of 'initialize' accepts this call") }
    end

    context "with a raise of a class that has no initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        Primitive.raise_exception(StandardError)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'initialize' accepts this call") }
    end

    context "with an exception that nothing takes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        show(1)
        Primitive.raise_exception(Boom)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct Object {};
        struct Boom_1 {};
        void initialize_2(::BareRuby::aot::Boom_1*);
        void initialize_2(::BareRuby::aot::Boom_1* self_3) {
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_4{&main_object};
              ::BareRuby::aot::Boom_1* region_5 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              ::BareRuby::Object::show(1);
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_2(region_5);
              throw region_5;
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

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_1*'
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception that a native method raises" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :risky, function: :risky, returns: Int, raises: [Boom], parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        a = begin
          risky(1)
        rescue Boom
          2
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct Object {};
        struct Boom_1 {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_2{&main_object};
              int32_t a_3{};
              {
                const std::size_t top_6 = ::BareRuby::exception_top;
                try {
                  a_3 = ::BareRuby::Object::risky(1);
                } catch (::BareRuby::aot::Boom_1* exception_4) {
                  ::BareRuby::Handling handling_5{exception_4};
                  a_3 = 2;
                  ::BareRuby::exception_top = top_6;
                }
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with exceptions that are raised again by name and without a name" do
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
        class StandardError < Exception
        end
        class Boom < StandardError
          def initialize
            @code = 4
          end
          def add(value) = @code = value
          def code = @code || 0
        end
        def again = Primitive.raise_exception
        def named
          Primitive.raise_exception(Boom)
        rescue Boom => e
          show(e.code)
          e.add(5)
          Primitive.raise_exception(e)
        end
        def unnamed
          named
        rescue Boom => e
          show(e.code)
          e.add(6)
          Primitive.raise_exception
        end
        def outer
          unnamed
        rescue Boom => e
          show(e.code)
          e.add(7)
          again
        end
        def made
          boom = Boom.new
          boom.add(5)
          Primitive.raise_exception(boom)
        end
        x = begin
          outer
        rescue Boom => e
          e.code
        end
        show(x)
        y = begin
          made
        rescue Boom => e
          e.code
        end
        show(y)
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
        ::BareRuby::aot::Boom_1* new_2(::BareRuby::aot::Boom_1*);
        int32_t initialize_3(::BareRuby::aot::Boom_1*);
        int32_t add_4(::BareRuby::aot::Boom_1*, int32_t);
        int32_t code_5(::BareRuby::aot::Boom_1*);
        [[noreturn]] void again_6(::BareRuby::aot::Object*);
        [[noreturn]] void named_7(::BareRuby::aot::Object*);
        [[noreturn]] void unnamed_8(::BareRuby::aot::Object*);
        [[noreturn]] void outer_9(::BareRuby::aot::Object*);
        [[noreturn]] void made_10(::BareRuby::aot::Object*);
        ::BareRuby::aot::Boom_1* new_2(::BareRuby::aot::Boom_1* region_11) {
          *region_11 = ::BareRuby::aot::Boom_1{};
          ::BareRuby::aot::initialize_3(region_11);
          return region_11;
        }
        int32_t initialize_3(::BareRuby::aot::Boom_1* self_12) {
          return (self_12->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t add_4(::BareRuby::aot::Boom_1* self_13, int32_t value_14) {
          return (self_13->code = ::BareRuby::Nilable<int32_t>{true, value_14}).value;
        }
        int32_t code_5(::BareRuby::aot::Boom_1* self_15) {
          if (self_15->code.present) {
            return self_15->code.value;
          } else {
            return 0;
          }
        }
        [[noreturn]] void again_6(::BareRuby::aot::Object* self_16) {
          if (::BareRuby::current == nullptr) std::terminate();
          throw;
        }
        [[noreturn]] void named_7(::BareRuby::aot::Object* self_17) {
          ::BareRuby::aot::Boom_1* exception_21{};
          {
            try {
              ::BareRuby::aot::Boom_1* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_3(region_18);
              throw region_18;
            } catch (::BareRuby::aot::Boom_1* e_19) {
              ::BareRuby::Handling handling_20{e_19};
              ::BareRuby::Object::show(::BareRuby::aot::code_5(e_19));
              ::BareRuby::aot::add_4(e_19, 5);
              exception_21 = e_19;
              if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_21) std::terminate();
              throw exception_21;
            }
          }
        }
        [[noreturn]] void unnamed_8(::BareRuby::aot::Object* self_22) {
          {
            try {
              ::BareRuby::aot::named_7(self_22);
            } catch (::BareRuby::aot::Boom_1* e_23) {
              ::BareRuby::Handling handling_24{e_23};
              ::BareRuby::Object::show(::BareRuby::aot::code_5(e_23));
              ::BareRuby::aot::add_4(e_23, 6);
              throw;
            }
          }
        }
        [[noreturn]] void outer_9(::BareRuby::aot::Object* self_25) {
          {
            try {
              ::BareRuby::aot::unnamed_8(self_25);
            } catch (::BareRuby::aot::Boom_1* e_26) {
              ::BareRuby::Handling handling_27{e_26};
              ::BareRuby::Object::show(::BareRuby::aot::code_5(e_26));
              ::BareRuby::aot::add_4(e_26, 7);
              ::BareRuby::aot::again_6(self_25);
            }
          }
        }
        [[noreturn]] void made_10(::BareRuby::aot::Object* self_28) {
          ::BareRuby::aot::Boom_1* boom_29{};
          ::BareRuby::aot::Boom_1* exception_31{};
          ::BareRuby::aot::Boom_1* region_30 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          boom_29 = ::BareRuby::aot::new_2(region_30);
          ::BareRuby::aot::add_4(boom_29, 5);
          exception_31 = boom_29;
          if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_31) std::terminate();
          throw exception_31;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_32{&main_object};
              int32_t x_33{};
              int32_t y_34{};
              {
                const std::size_t top_37 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::outer_9(self_32);
                } catch (::BareRuby::aot::Boom_1* e_35) {
                  ::BareRuby::Handling handling_36{e_35};
                  x_33 = ::BareRuby::aot::code_5(e_35);
                  ::BareRuby::exception_top = top_37;
                }
              }
              ::BareRuby::Object::show(x_33);
              {
                const std::size_t top_40 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::made_10(self_32);
                } catch (::BareRuby::aot::Boom_1* e_38) {
                  ::BareRuby::Handling handling_39{e_38};
                  y_34 = ::BareRuby::aot::code_5(e_38);
                  ::BareRuby::exception_top = top_40;
                }
              }
              ::BareRuby::Object::show(y_34);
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
      it { expect(gxx_errors(files)).to be_empty }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 8\n5 8\n6 8\n7 0\n5 0\n") }
    end

    context "with a raise without arguments while no exception is handled" do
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
        class RuntimeError < StandardError
        end
        class Boom < StandardError
        end
        def again = Primitive.raise_exception
        def after
          begin
            Primitive.raise_exception(Boom)
          rescue Boom
            show(3)
          end
          again
        end
        x = begin
          after
        rescue RuntimeError
          4
        end
        show(x)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct RuntimeError_2;
        struct Object {};
        struct Boom_1 {};
        struct RuntimeError_2 {};
        [[noreturn]] void fail_RuntimeError_3();
        void initialize_4(::BareRuby::aot::Boom_1*);
        void initialize_5(::BareRuby::aot::RuntimeError_2*);
        [[noreturn]] void again_6(::BareRuby::aot::Object*);
        [[noreturn]] void after_7(::BareRuby::aot::Object*);
        [[noreturn]] void fail_RuntimeError_3() {
          ::BareRuby::aot::RuntimeError_2* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_8);
          throw region_8;
        }
        void initialize_4(::BareRuby::aot::Boom_1* self_9) {
        }
        void initialize_5(::BareRuby::aot::RuntimeError_2* self_10) {
        }
        [[noreturn]] void again_6(::BareRuby::aot::Object* self_11) {
          if (::BareRuby::current == nullptr) ::BareRuby::aot::fail_RuntimeError_3();
          throw;
        }
        [[noreturn]] void after_7(::BareRuby::aot::Object* self_12) {
          {
            const std::size_t top_16 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_4(region_13);
              throw region_13;
            } catch (::BareRuby::aot::Boom_1* exception_14) {
              ::BareRuby::Handling handling_15{exception_14};
              ::BareRuby::Object::show(3);
              ::BareRuby::exception_top = top_16;
            }
          }
          ::BareRuby::aot::again_6(self_12);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_17{&main_object};
              int32_t x_18{};
              {
                const std::size_t top_21 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::after_7(self_17);
                } catch (::BareRuby::aot::RuntimeError_2* exception_19) {
                  ::BareRuby::Handling handling_20{exception_19};
                  x_18 = 4;
                  ::BareRuby::exception_top = top_21;
                }
              }
              ::BareRuby::Object::show(x_18);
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 1\n4 0\n") }
    end

    context "with a raise without arguments in a program without RuntimeError" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        show(1)
        Primitive.raise_exception
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_1{&main_object};
              ::BareRuby::Object::show(1);
              if (::BareRuby::current == nullptr) std::terminate();
              throw;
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

      let(:expected_output) { <<~TEXT }
        1 0
        terminate called without an active exception
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a raise without arguments in an ensure clause after its rescue clause" do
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
        def again = Primitive.raise_exception
        def run(a, b)
          begin
            Primitive.raise_exception(Boom)
          rescue Boom
            show(1)
            Primitive.raise_exception if a
          ensure
            show(2)
            again if b
          end
        rescue Boom
          show(3)
        end
        run(true, true)
        run(false, false)
        run(false, true)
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

      let(:expected_output) { <<~TEXT }
        1 8
        2 8
        3 8
        1 8
        2 8
        1 8
        2 8
        terminate called after throwing an instance of 'BareRuby::aot::Boom_1*'
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception raised while another one is handled" do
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
        end
        class Stop < StandardError
        end
        def stop = Primitive.raise_exception(Stop)
        x = begin
          begin
            Primitive.raise_exception(Boom)
          rescue Boom
            show(1)
            stop
          end
        rescue Stop
          2
        end
        show(x)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Stop_1;
        struct Boom_2;
        struct Object {};
        struct Stop_1 {};
        struct Boom_2 {};
        void initialize_3(::BareRuby::aot::Boom_2*);
        void initialize_4(::BareRuby::aot::Stop_1*);
        [[noreturn]] void stop_5(::BareRuby::aot::Object*);
        void initialize_3(::BareRuby::aot::Boom_2* self_6) {
        }
        void initialize_4(::BareRuby::aot::Stop_1* self_7) {
        }
        [[noreturn]] void stop_5(::BareRuby::aot::Object* self_8) {
          ::BareRuby::aot::Stop_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_4(region_9);
          throw region_9;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_10{&main_object};
              {
                {
                  try {
                    ::BareRuby::aot::Boom_2* region_11 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
                    if (::BareRuby::handled != nullptr) std::terminate();
                    ::BareRuby::aot::initialize_3(region_11);
                    throw region_11;
                  } catch (::BareRuby::aot::Boom_2* exception_12) {
                    ::BareRuby::Handling handling_13{exception_12};
                    ::BareRuby::Object::show(1);
                    ::BareRuby::aot::stop_5(self_10);
                  }
                }
              }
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

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_2*'
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an exception created earlier that is raised while another one is handled" do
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
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        class Stop < StandardError
        end
        def raise_created(stop) = Primitive.raise_exception(stop)
        x = begin
          stop = Stop.new
          begin
            Primitive.raise_exception(Boom)
          rescue Boom
            show(1)
            raise_created(stop)
          end
        rescue Stop
          2
        end
        show(x)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Stop_1;
        struct Boom_2;
        struct Object {};
        struct Stop_1 {};
        struct Boom_2 {};
        void initialize_3(::BareRuby::aot::Stop_1*);
        void initialize_4(::BareRuby::aot::Boom_2*);
        ::BareRuby::aot::Stop_1* new_5(::BareRuby::aot::Stop_1*);
        [[noreturn]] void raise_created_6(::BareRuby::aot::Object*, ::BareRuby::aot::Stop_1*);
        void initialize_3(::BareRuby::aot::Stop_1* self_7) {
        }
        void initialize_4(::BareRuby::aot::Boom_2* self_8) {
        }
        ::BareRuby::aot::Stop_1* new_5(::BareRuby::aot::Stop_1* region_9) {
          *region_9 = ::BareRuby::aot::Stop_1{};
          ::BareRuby::aot::initialize_3(region_9);
          return region_9;
        }
        [[noreturn]] void raise_created_6(::BareRuby::aot::Object* self_10, ::BareRuby::aot::Stop_1* stop_11) {
          ::BareRuby::aot::Stop_1* exception_12{};
          exception_12 = stop_11;
          if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_12) std::terminate();
          throw exception_12;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::Stop_1 region_13{};
          try {
            {
              ::BareRuby::aot::Object* self_14{&main_object};
              ::BareRuby::aot::Stop_1* stop_15{};
              {
                stop_15 = ::BareRuby::aot::new_5(&region_13);
                {
                  try {
                    ::BareRuby::aot::Boom_2* region_16 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
                    if (::BareRuby::handled != nullptr) std::terminate();
                    ::BareRuby::aot::initialize_4(region_16);
                    throw region_16;
                  } catch (::BareRuby::aot::Boom_2* exception_17) {
                    ::BareRuby::Handling handling_18{exception_17};
                    ::BareRuby::Object::show(1);
                    ::BareRuby::aot::raise_created_6(self_14, stop_15);
                  }
                }
              }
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

      let(:expected_output) { <<~TEXT }
        1 1
        terminate called after throwing an instance of 'BareRuby::aot::Boom_2*'
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with exceptions that hold an array and a range of the method they leave" do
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
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          def begin = @begin
        end
        class ListError < StandardError
          def initialize(list, range)
            @list = list
            @range = range
          end
          def second = @list[1] || 0
          def start = @range.begin
        end
        def failed(value) = Primitive.raise_exception(ListError.new([4, value], value..6))
        def second
          failed(5)
        rescue ListError => e
          e.second
        end
        def start
          failed(3)
        rescue ListError => e
          e.start
        end
        show(second)
        show(start)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "array.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct ListError_1;
        struct Range_2;
        struct Object {};
        struct ListError_1 {
          ::BareRuby::Array<int32_t>* list{};
          ::BareRuby::aot::Range_2* range{};
        };
        struct Range_2 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::aot::ListError_1* new_3(::BareRuby::aot::ListError_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
        ::BareRuby::Nilable<int32_t> aref_4(::BareRuby::Array<int32_t>*, int32_t);
        int32_t begin_5(::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Range_2* initialize_6(::BareRuby::aot::ListError_1*, ::BareRuby::Array<int32_t>*, ::BareRuby::aot::Range_2*);
        int32_t second_7(::BareRuby::aot::ListError_1*);
        int32_t start_8(::BareRuby::aot::ListError_1*);
        [[noreturn]] void failed_9(::BareRuby::aot::Object*, int32_t);
        int32_t second_10(::BareRuby::aot::Object*);
        int32_t start_11(::BareRuby::aot::Object*);
        ::BareRuby::aot::ListError_1* new_3(::BareRuby::aot::ListError_1* region_12, ::BareRuby::Array<int32_t>* forwarded_13, ::BareRuby::aot::Range_2* forwarded_14) {
          ::BareRuby::Array<int32_t>* arg_15{};
          ::BareRuby::aot::Range_2* arg_16{};
          arg_15 = forwarded_13;
          arg_16 = forwarded_14;
          *region_12 = ::BareRuby::aot::ListError_1{};
          ::BareRuby::aot::initialize_6(region_12, arg_15, arg_16);
          return region_12;
        }
        ::BareRuby::Nilable<int32_t> aref_4(::BareRuby::Array<int32_t>* self_17, int32_t index_18) {
          int32_t* element_19{};
          return (element_19 = self_17->at(index_18), element_19 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_19} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t begin_5(::BareRuby::aot::Range_2* self_20) {
          return self_20->begin;
        }
        ::BareRuby::aot::Range_2* initialize_6(::BareRuby::aot::ListError_1* self_21, ::BareRuby::Array<int32_t>* list_22, ::BareRuby::aot::Range_2* range_23) {
          self_21->list = list_22;
          return (self_21->range = range_23);
        }
        int32_t second_7(::BareRuby::aot::ListError_1* self_24) {
          ::BareRuby::Array<int32_t>* arg_25{};
          ::BareRuby::Nilable<int32_t> left_26{};
          if ((left_26 = (arg_25 = self_24->list, (arg_25 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::aref_4(arg_25, 1))).present) {
            return left_26.value;
          } else {
            return 0;
          }
        }
        int32_t start_8(::BareRuby::aot::ListError_1* self_27) {
          ::BareRuby::aot::Range_2* arg_28{};
          return (arg_28 = self_27->range, (arg_28 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::begin_5(arg_28));
        }
        [[noreturn]] void failed_9(::BareRuby::aot::Object* self_29, int32_t value_30) {
          ::BareRuby::aot::ListError_1* exception_34{};
          ::BareRuby::Array<int32_t>* arg_35{};
          ::BareRuby::aot::Range_2* arg_36{};
          ::BareRuby::aot::ListError_1* region_31 = ::BareRuby::allocate_exception<::BareRuby::aot::ListError_1>();
          ::BareRuby::ArrayRegion<int32_t, 2>* region_32 = \
        ::BareRuby::allocate_exception<::BareRuby::ArrayRegion<int32_t, 2>>();
          ::BareRuby::aot::Range_2* region_33 = ::BareRuby::allocate_exception<::BareRuby::aot::Range_2>();
          exception_34 = (arg_35 = region_32->assign({4, value_30}), arg_36 = &(*region_33 = \
        ::BareRuby::aot::Range_2{value_30, 6, false}), ::BareRuby::aot::new_3(region_31, arg_35, arg_36));
          if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_34) std::terminate();
          throw exception_34;
        }
        int32_t second_10(::BareRuby::aot::Object* self_37) {
          int32_t value_40{};
          {
            const std::size_t top_41 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::failed_9(self_37, 5);
            } catch (::BareRuby::aot::ListError_1* e_38) {
              ::BareRuby::Handling handling_39{e_38};
              value_40 = ::BareRuby::aot::second_7(e_38);
              ::BareRuby::exception_top = top_41;
              return value_40;
            }
          }
        }
        int32_t start_11(::BareRuby::aot::Object* self_42) {
          int32_t value_45{};
          {
            const std::size_t top_46 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::failed_9(self_42, 3);
            } catch (::BareRuby::aot::ListError_1* e_43) {
              ::BareRuby::Handling handling_44{e_43};
              value_45 = ::BareRuby::aot::start_8(e_43);
              ::BareRuby::exception_top = top_46;
              return value_45;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_47{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::second_10(self_47));
              ::BareRuby::Object::show(::BareRuby::aot::start_11(self_47));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5 0\n3 0\n") }
    end

    context "with a raise whose argument raises" do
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
        def failed = Primitive.raise_exception(Boom)
        def raised = Primitive.raise_exception(failed)
        x = begin
          raised
        rescue Boom => e
          e.code
        end
        show(x)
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
        int32_t code_3(::BareRuby::aot::Boom_1*);
        [[noreturn]] void failed_4(::BareRuby::aot::Object*);
        [[noreturn]] void raised_5(::BareRuby::aot::Object*);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_6) {
          return (self_6->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_3(::BareRuby::aot::Boom_1* self_7) {
          if (self_7->code.present) {
            return self_7->code.value;
          } else {
            return 0;
          }
        }
        [[noreturn]] void failed_4(::BareRuby::aot::Object* self_8) {
          ::BareRuby::aot::Boom_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_2(region_9);
          throw region_9;
        }
        [[noreturn]] void raised_5(::BareRuby::aot::Object* self_10) {
          ::BareRuby::aot::failed_4(self_10);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_11{&main_object};
              int32_t x_12{};
              {
                const std::size_t top_15 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::raised_5(self_11);
                } catch (::BareRuby::aot::Boom_1* e_13) {
                  ::BareRuby::Handling handling_14{e_13};
                  x_12 = ::BareRuby::aot::code_3(e_13);
                  ::BareRuby::exception_top = top_15;
                }
              }
              ::BareRuby::Object::show(x_12);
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n") }
    end
  end
end

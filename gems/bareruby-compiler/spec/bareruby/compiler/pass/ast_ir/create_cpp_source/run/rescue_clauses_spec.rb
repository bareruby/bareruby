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

    context "with begins whose rescue clauses no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def same(n) = n
        def pick(c)
          begin
            return 1 if c
          rescue
            nil
          else
            2
          end
        end
        a = begin
          b = 3
          b
        rescue => e
          4
        end
        c = begin
          same(5)
        rescue
          6
        else
          7.5
        end
        d = same((8 rescue nil))
        e = pick(true)
        f = pick(false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t same_1(::BareRuby::aot::Object*, int32_t);
        int32_t pick_2(::BareRuby::aot::Object*, bool);
        int32_t same_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
          return n_4;
        }
        int32_t pick_2(::BareRuby::aot::Object* self_5, bool c_6) {
          {
            if (c_6) {
              return 1;
            }
            return 2;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_7{&main_object};
            int32_t a_8{};
            int32_t b_9{};
            int32_t e_10{};
            float c_11{};
            int32_t d_12{};
            int32_t f_13{};
            int32_t arg_14{};
            {
              b_9 = 3;
              a_8 = b_9;
            }
            {
              ::BareRuby::aot::same_1(self_7, 5);
              c_11 = 7.5f;
            }
            {
              {
                arg_14 = 8;
              }
            }
            d_12 = ::BareRuby::aot::same_1(self_7, arg_14);
            e_10 = ::BareRuby::aot::pick_2(self_7, true);
            f_13 = ::BareRuby::aot::pick_2(self_7, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
        class Stop < StandardError
        end
        def risky(a, b)
          Primitive.raise_exception(Boom) if a
          Primitive.raise_exception(Stop) if b
          3
        end
        def kind(a, b)
          risky(a, b)
        rescue Stop
          5
        rescue StandardError => e
          e.code
        end
        show(kind(false, false))
        show(kind(true, false))
        show(kind(false, true))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct Stop_2;
        struct Object {};
        struct Boom_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        struct Stop_2 {};
        void initialize_3(::BareRuby::aot::Stop_2*);
        int32_t initialize_4(::BareRuby::aot::Boom_1*);
        int32_t code_5(::BareRuby::aot::Boom_1*);
        int32_t risky_6(::BareRuby::aot::Object*, bool, bool);
        int32_t kind_7(::BareRuby::aot::Object*, bool, bool);
        void initialize_3(::BareRuby::aot::Stop_2* self_8) {
        }
        int32_t initialize_4(::BareRuby::aot::Boom_1* self_9) {
          return (self_9->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_5(::BareRuby::aot::Boom_1* self_10) {
          if (self_10->code.present) {
            return self_10->code.value;
          } else {
            return 0;
          }
        }
        int32_t risky_6(::BareRuby::aot::Object* self_11, bool a_12, bool b_13) {
          if (a_12) {
            ::BareRuby::aot::Boom_1* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_4(region_14);
            throw region_14;
          }
          if (b_13) {
            ::BareRuby::aot::Stop_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_2>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_3(region_15);
            throw region_15;
          }
          return 3;
        }
        int32_t kind_7(::BareRuby::aot::Object* self_16, bool a_17, bool b_18) {
          bool arg_19{};
          bool arg_20{};
          int32_t value_23{};
          int32_t value_27{};
          {
            const std::size_t top_24 = ::BareRuby::exception_top;
            try {
              return (arg_19 = a_17, arg_20 = b_18, ::BareRuby::aot::risky_6(self_16, arg_19, arg_20));
            } catch (::BareRuby::aot::Stop_2* exception_21) {
              ::BareRuby::Handling handling_22{exception_21};
              value_23 = 5;
              ::BareRuby::exception_top = top_24;
              return value_23;
            } catch (::BareRuby::aot::Boom_1* e_25) {
              ::BareRuby::Handling handling_26{e_25};
              value_27 = ::BareRuby::aot::code_5(e_25);
              ::BareRuby::exception_top = top_24;
              return value_27;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_28{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_28, false, false));
              ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_28, true, false));
              ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_28, false, true));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 0\n4 0\n5 0\n") }
    end

    context "with an else clause after rescue clauses that give a value and that return" do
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
        class Stop < StandardError
        end
        def risky(a, b)
          Primitive.raise_exception(Boom) if a
          Primitive.raise_exception(Stop) if b
          3
        end
        def value(a, b)
          x = begin
            risky(a, b)
          rescue Boom => e
            e.code
          rescue Stop => e
            7
          else
            6
          end
          x
        end
        show(value(false, false))
        show(value(true, false))
        show(value(false, true))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct Stop_2;
        struct Object {};
        struct Boom_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        struct Stop_2 {};
        void initialize_3(::BareRuby::aot::Stop_2*);
        int32_t initialize_4(::BareRuby::aot::Boom_1*);
        int32_t code_5(::BareRuby::aot::Boom_1*);
        int32_t risky_6(::BareRuby::aot::Object*, bool, bool);
        int32_t value_7(::BareRuby::aot::Object*, bool, bool);
        void initialize_3(::BareRuby::aot::Stop_2* self_8) {
        }
        int32_t initialize_4(::BareRuby::aot::Boom_1* self_9) {
          return (self_9->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_5(::BareRuby::aot::Boom_1* self_10) {
          if (self_10->code.present) {
            return self_10->code.value;
          } else {
            return 0;
          }
        }
        int32_t risky_6(::BareRuby::aot::Object* self_11, bool a_12, bool b_13) {
          if (a_12) {
            ::BareRuby::aot::Boom_1* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_4(region_14);
            throw region_14;
          }
          if (b_13) {
            ::BareRuby::aot::Stop_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_2>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_3(region_15);
            throw region_15;
          }
          return 3;
        }
        int32_t value_7(::BareRuby::aot::Object* self_16, bool a_17, bool b_18) {
          int32_t x_19{};
          bool arg_20{};
          bool arg_21{};
          {
            const std::size_t top_24 = ::BareRuby::exception_top;
            try {
              (arg_20 = a_17, arg_21 = b_18, ::BareRuby::aot::risky_6(self_16, arg_20, arg_21));
            } catch (::BareRuby::aot::Boom_1* e_22) {
              ::BareRuby::Handling handling_23{e_22};
              x_19 = ::BareRuby::aot::code_5(e_22);
              ::BareRuby::exception_top = top_24;
              goto end_1;
            } catch (::BareRuby::aot::Stop_2* e_25) {
              ::BareRuby::Handling handling_26{e_25};
              x_19 = 7;
              ::BareRuby::exception_top = top_24;
              goto end_1;
            }
            {
              x_19 = 6;
            }
            end_1:;
          }
          return x_19;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_27{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, false, false));
              ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, true, false));
              ::BareRuby::Object::show(::BareRuby::aot::value_7(self_27, false, true));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6 0\n4 0\n7 0\n") }
    end

    context "with an else clause whose exception a begin around it takes" do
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
          2
        end
        def outer
          begin
            fail_with(false)
          rescue Boom
            8
          else
            show(1)
            fail_with(true)
          end
        rescue Boom
          9
        end
        show(outer)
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
        int32_t outer_4(::BareRuby::aot::Object*);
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
          return 2;
        }
        int32_t outer_4(::BareRuby::aot::Object* self_9) {
          int32_t value_12{};
          int32_t value_16{};
          {
            const std::size_t top_17 = ::BareRuby::exception_top;
            try {
              {
                const std::size_t top_13 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::fail_with_3(self_9, false);
                } catch (::BareRuby::aot::Boom_1* exception_10) {
                  ::BareRuby::Handling handling_11{exception_10};
                  value_12 = 8;
                  ::BareRuby::exception_top = top_13;
                  return value_12;
                }
                {
                  ::BareRuby::Object::show(1);
                  return ::BareRuby::aot::fail_with_3(self_9, true);
                }
              }
            } catch (::BareRuby::aot::Boom_1* exception_14) {
              ::BareRuby::Handling handling_15{exception_14};
              value_16 = 9;
              ::BareRuby::exception_top = top_17;
              return value_16;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_18{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::outer_4(self_18));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n9 0\n") }
    end

    context "with an exception whose initialize creates an instance and that goes through a method" do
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
        class Pin
          def initialize(number)
            @number = number
          end
          def number = @number || 0
        end
        class Boom < StandardError
          def initialize
            @pin = Pin.new(6)
          end
          def pin = @pin
        end
        def inner = Primitive.raise_exception(Boom)
        def middle(a)
          inner if a
          1
        end
        def outer
          middle(true)
        rescue Boom => e
          pin = e.pin
          pin ? pin.number : 0
        end
        show(outer)
        show(outer)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Boom_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Boom_2 {
          ::BareRuby::aot::Pin_1* pin{};
        };
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, int32_t);
        int32_t initialize_4(::BareRuby::aot::Pin_1*, int32_t);
        int32_t number_5(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* initialize_6(::BareRuby::aot::Boom_2*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* pin_7(::BareRuby::aot::Boom_2*);
        [[noreturn]] void inner_8(::BareRuby::aot::Object*);
        int32_t middle_9(::BareRuby::aot::Object*, bool);
        int32_t outer_10(::BareRuby::aot::Object*);
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_11, int32_t forwarded_12) {
          *region_11 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_11, forwarded_12);
          return region_11;
        }
        int32_t initialize_4(::BareRuby::aot::Pin_1* self_13, int32_t number_14) {
          return (self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14}).value;
        }
        int32_t number_5(::BareRuby::aot::Pin_1* self_15) {
          if (self_15->number.present) {
            return self_15->number.value;
          } else {
            return 0;
          }
        }
        ::BareRuby::aot::Pin_1* initialize_6(::BareRuby::aot::Boom_2* self_16, ::BareRuby::aot::Pin_1* region_17) {
          return (self_16->pin = ::BareRuby::aot::new_3(region_17, 6));
        }
        ::BareRuby::aot::Pin_1* pin_7(::BareRuby::aot::Boom_2* self_18) {
          return self_18->pin;
        }
        [[noreturn]] void inner_8(::BareRuby::aot::Object* self_19) {
          ::BareRuby::aot::Boom_2* region_20 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
          ::BareRuby::aot::Pin_1* region_21 = ::BareRuby::allocate_exception<::BareRuby::aot::Pin_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_20, region_21);
          throw region_20;
        }
        int32_t middle_9(::BareRuby::aot::Object* self_22, bool a_23) {
          if (a_23) {
            ::BareRuby::aot::inner_8(self_22);
          }
          return 1;
        }
        int32_t outer_10(::BareRuby::aot::Object* self_24) {
          int32_t value_28{};
          ::BareRuby::aot::Pin_1* arg_29{};
          {
            const std::size_t top_30 = ::BareRuby::exception_top;
            try {
              return ::BareRuby::aot::middle_9(self_24, true);
            } catch (::BareRuby::aot::Boom_2* e_25) {
              ::BareRuby::Handling handling_26{e_25};
              ::BareRuby::aot::Pin_1* pin_27{};
              pin_27 = ::BareRuby::aot::pin_7(e_25);
              if (pin_27 != nullptr) {
                value_28 = (arg_29 = pin_27, (arg_29 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_5(arg_29));
              } else {
                value_28 = 0;
              }
              ::BareRuby::exception_top = top_30;
              return value_28;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_31{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::outer_10(self_31));
              ::BareRuby::Object::show(::BareRuby::aot::outer_10(self_31));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6 0\n6 0\n") }
    end

    context "with an else clause after statements that always return" do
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
        def failed(a)
          Primitive.raise_exception(Boom) if a
          3
        end
        def tried(a)
          begin
            return failed(a)
          rescue Boom
            4
          else
            show(5)
          end
        end
        show(tried(false))
        show(tried(true))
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
        int32_t failed_3(::BareRuby::aot::Object*, bool);
        int32_t tried_4(::BareRuby::aot::Object*, bool);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
          return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t failed_3(::BareRuby::aot::Object* self_6, bool a_7) {
          if (a_7) {
            ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_2(region_8);
            throw region_8;
          }
          return 3;
        }
        int32_t tried_4(::BareRuby::aot::Object* self_9, bool a_10) {
          int32_t value_13{};
          {
            const std::size_t top_14 = ::BareRuby::exception_top;
            try {
              return ::BareRuby::aot::failed_3(self_9, a_10);
            } catch (::BareRuby::aot::Boom_1* exception_11) {
              ::BareRuby::Handling handling_12{exception_11};
              value_13 = 4;
              ::BareRuby::exception_top = top_14;
              return value_13;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_15{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::tried_4(self_15, false));
              ::BareRuby::Object::show(::BareRuby::aot::tried_4(self_15, true));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 0\n4 0\n") }
    end

    context "with an exception variable that has a value before the begin" do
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
        e = nil
        begin
          failed
        rescue Boom => e
          show(e.code)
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
        struct Boom_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        int32_t initialize_2(::BareRuby::aot::Boom_1*);
        int32_t code_3(::BareRuby::aot::Boom_1*);
        [[noreturn]] void failed_4(::BareRuby::aot::Object*);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
          return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_3(::BareRuby::aot::Boom_1* self_6) {
          if (self_6->code.present) {
            return self_6->code.value;
          } else {
            return 0;
          }
        }
        [[noreturn]] void failed_4(::BareRuby::aot::Object* self_7) {
          ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_2(region_8);
          throw region_8;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_9{&main_object};
              ::BareRuby::aot::Boom_1* e_10{};
              e_10 = nullptr;
              {
                const std::size_t top_13 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::failed_4(self_9);
                } catch (::BareRuby::aot::Boom_1* exception_11) {
                  ::BareRuby::Handling handling_12{exception_11};
                  e_10 = exception_11;
                  ::BareRuby::Object::show(::BareRuby::aot::code_3(e_10));
                  ::BareRuby::exception_top = top_13;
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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 8\n") }
    end

    context "with rescue clauses that leave with return, break and next" do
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
        def returned
          begin
            fail_with(true)
          rescue Boom => e
            return e.code
          end
          2
        end
        def broken
          while true
            begin
              fail_with(true)
            rescue Boom => e
              break e.code
            end
          end
        end
        def repeated
          first = true
          while true
            begin
              fail_with(first)
            rescue Boom
              first = false
              next
            end
            break
          end
          8
        end
        def nested
          begin
            fail_with(true)
          rescue Boom
            begin
              fail_with(false)
              return 9
            rescue Boom
              3
            end
          end
        end
        show(returned)
        show(broken || 0)
        show(repeated)
        show(nested)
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
        int32_t fail_with_4(::BareRuby::aot::Object*, bool);
        int32_t returned_5(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> broken_6(::BareRuby::aot::Object*);
        int32_t repeated_7(::BareRuby::aot::Object*);
        int32_t nested_8(::BareRuby::aot::Object*);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_9) {
          return (self_9->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_3(::BareRuby::aot::Boom_1* self_10) {
          if (self_10->code.present) {
            return self_10->code.value;
          } else {
            return 0;
          }
        }
        int32_t fail_with_4(::BareRuby::aot::Object* self_11, bool a_12) {
          if (a_12) {
            ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_2(region_13);
            throw region_13;
          }
          return 1;
        }
        int32_t returned_5(::BareRuby::aot::Object* self_14) {
          int32_t value_17{};
          {
            const std::size_t top_18 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::fail_with_4(self_14, true);
            } catch (::BareRuby::aot::Boom_1* e_15) {
              ::BareRuby::Handling handling_16{e_15};
              value_17 = ::BareRuby::aot::code_3(e_15);
              ::BareRuby::exception_top = top_18;
              return value_17;
            }
          }
          return 2;
        }
        ::BareRuby::Nilable<int32_t> broken_6(::BareRuby::aot::Object* self_19) {
          ::BareRuby::Nilable<int32_t> value_22{};
          while (true) {
            if (!(true)) {
              return ::BareRuby::Nilable<int32_t>{};
            }
            {
              const std::size_t top_23 = ::BareRuby::exception_top;
              try {
                ::BareRuby::aot::fail_with_4(self_19, true);
              } catch (::BareRuby::aot::Boom_1* e_20) {
                ::BareRuby::Handling handling_21{e_20};
                value_22 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::code_3(e_20)};
                ::BareRuby::exception_top = top_23;
                return value_22;
              }
            }
          }
        }
        int32_t repeated_7(::BareRuby::aot::Object* self_24) {
          bool first_25{};
          first_25 = true;
          while (true) {
            {
              const std::size_t top_28 = ::BareRuby::exception_top;
              try {
                ::BareRuby::aot::fail_with_4(self_24, first_25);
              } catch (::BareRuby::aot::Boom_1* exception_26) {
                ::BareRuby::Handling handling_27{exception_26};
                first_25 = false;
                ::BareRuby::exception_top = top_28;
                continue;
              }
            }
            break;
          }
          return 8;
        }
        int32_t nested_8(::BareRuby::aot::Object* self_29) {
          int32_t value_32{};
          {
            const std::size_t top_33 = ::BareRuby::exception_top;
            try {
              return ::BareRuby::aot::fail_with_4(self_29, true);
            } catch (::BareRuby::aot::Boom_1* exception_30) {
              ::BareRuby::Handling handling_31{exception_30};
              {
                ::BareRuby::aot::fail_with_4(self_29, false);
                value_32 = 9;
                ::BareRuby::exception_top = top_33;
                return value_32;
              }
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_34{&main_object};
              ::BareRuby::Nilable<int32_t> left_35{};
              ::BareRuby::Object::show(::BareRuby::aot::returned_5(self_34));
              ::BareRuby::Object::show(((left_35 = ::BareRuby::aot::broken_6(self_34)).present ? left_35.value : 0));
              ::BareRuby::Object::show(::BareRuby::aot::repeated_7(self_34));
              ::BareRuby::Object::show(::BareRuby::aot::nested_8(self_34));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n4 0\n8 0\n9 0\n") }
    end

    context "with a return from the program and a break from a block in rescue clauses" do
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
        def twice
          yield
          yield
        end
        x = twice do
          begin
            Primitive.raise_exception(Boom)
          rescue Boom => e
            break e.code
          end
        end
        show(x || 0)
        begin
          Primitive.raise_exception(Boom)
        rescue Boom
          show(5)
          return
        end
        show(6)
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
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_4) {
          return (self_4->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_3(::BareRuby::aot::Boom_1* self_5) {
          if (self_5->code.present) {
            return self_5->code.value;
          } else {
            return 0;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_6{&main_object};
              int32_t x_7{};
              ::BareRuby::aot::Object* self_8{};
              {
                self_8 = self_6;
                {
                  {
                    const std::size_t top_12 = ::BareRuby::exception_top;
                    try {
                      ::BareRuby::aot::Boom_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
                      if (::BareRuby::handled != nullptr) std::terminate();
                      ::BareRuby::aot::initialize_2(region_9);
                      throw region_9;
                    } catch (::BareRuby::aot::Boom_1* e_10) {
                      ::BareRuby::Handling handling_11{e_10};
                      x_7 = ::BareRuby::aot::code_3(e_10);
                      ::BareRuby::exception_top = top_12;
                      goto end_1;
                    }
                  }
                }
              }
              end_1:;
              ::BareRuby::Object::show(x_7);
              {
                const std::size_t top_16 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
                  if (::BareRuby::handled != nullptr) std::terminate();
                  ::BareRuby::aot::initialize_2(region_13);
                  throw region_13;
                } catch (::BareRuby::aot::Boom_1* exception_14) {
                  ::BareRuby::Handling handling_15{exception_14};
                  ::BareRuby::Object::show(5);
                  ::BareRuby::exception_top = top_16;
                  goto end_2;
                }
              }
            }
            end_2:;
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n5 8\n") }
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
        1 40
        2 56
        3 56
        4 71
        5 71
        6 71
        7 0
        8 24
        8 56
        9 64
        10 64
        11 40
        12 40
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with begins that raise in arguments, conditions and operands" do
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
        def pair(a, b)
          show(a)
          show(b)
        end
        pair(fail_with(false), begin
          fail_with(true)
        rescue Boom => e
          e.code
        end)
        if (begin; fail_with(true); false; rescue Boom; true; end)
          show(5)
        end
        y = nil
        y ||= begin
          fail_with(true)
        rescue Boom
          6
        end
        show(y || 0)
        show((begin; fail_with(true); rescue Boom; 4; end) || 5)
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
        int32_t fail_with_4(::BareRuby::aot::Object*, bool);
        void pair_5(::BareRuby::aot::Object*, int32_t, int32_t);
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
        int32_t fail_with_4(::BareRuby::aot::Object* self_8, bool a_9) {
          if (a_9) {
            ::BareRuby::aot::Boom_1* region_10 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_2(region_10);
            throw region_10;
          }
          return 1;
        }
        void pair_5(::BareRuby::aot::Object* self_11, int32_t a_12, int32_t b_13) {
          ::BareRuby::Object::show(a_12);
          ::BareRuby::Object::show(b_13);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_14{&main_object};
              ::BareRuby::Nilable<int32_t> y_15{};
              int32_t arg_16{};
              int32_t arg_17{};
              bool value_21{};
              int32_t arg_28{};
              arg_16 = ::BareRuby::aot::fail_with_4(self_14, false);
              {
                const std::size_t top_20 = ::BareRuby::exception_top;
                try {
                  arg_17 = ::BareRuby::aot::fail_with_4(self_14, true);
                } catch (::BareRuby::aot::Boom_1* e_18) {
                  ::BareRuby::Handling handling_19{e_18};
                  arg_17 = ::BareRuby::aot::code_3(e_18);
                  ::BareRuby::exception_top = top_20;
                }
              }
              ::BareRuby::aot::pair_5(self_14, arg_16, arg_17);
              {
                const std::size_t top_24 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::fail_with_4(self_14, true);
                  value_21 = false;
                } catch (::BareRuby::aot::Boom_1* exception_22) {
                  ::BareRuby::Handling handling_23{exception_22};
                  value_21 = true;
                  ::BareRuby::exception_top = top_24;
                }
              }
              if (value_21) {
                ::BareRuby::Object::show(5);
              }
              y_15 = ::BareRuby::Nilable<int32_t>{};
              {
                const std::size_t top_27 = ::BareRuby::exception_top;
                try {
                  y_15 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::fail_with_4(self_14, true)};
                } catch (::BareRuby::aot::Boom_1* exception_25) {
                  ::BareRuby::Handling handling_26{exception_25};
                  y_15 = ::BareRuby::Nilable<int32_t>{true, 6};
                  ::BareRuby::exception_top = top_27;
                }
              }
              ::BareRuby::Object::show((y_15.present ? y_15.value : 0));
              {
                const std::size_t top_31 = ::BareRuby::exception_top;
                try {
                  arg_28 = ::BareRuby::aot::fail_with_4(self_14, true);
                } catch (::BareRuby::aot::Boom_1* exception_29) {
                  ::BareRuby::Handling handling_30{exception_29};
                  arg_28 = 4;
                  ::BareRuby::exception_top = top_31;
                }
              }
              ::BareRuby::Object::show(arg_28);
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n4 0\n5 0\n6 0\n4 0\n") }
    end

    context "with a return of the program whose value raises" do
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
        begin
          return Primitive.raise_exception(Boom)
        rescue Boom => e
          show(e.code)
        end
        show(5)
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
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_4) {
          return (self_4->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_3(::BareRuby::aot::Boom_1* self_5) {
          if (self_5->code.present) {
            return self_5->code.value;
          } else {
            return 0;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_6{&main_object};
              {
                const std::size_t top_10 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::Boom_1* region_7 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
                  if (::BareRuby::handled != nullptr) std::terminate();
                  ::BareRuby::aot::initialize_2(region_7);
                  throw region_7;
                } catch (::BareRuby::aot::Boom_1* e_8) {
                  ::BareRuby::Handling handling_9{e_8};
                  ::BareRuby::Object::show(::BareRuby::aot::code_3(e_8));
                  ::BareRuby::exception_top = top_10;
                }
              }
              ::BareRuby::Object::show(5);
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 8\n5 0\n") }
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
        def returned
          failed
        rescue Boom
          return
        end
        def ended
          failed
        rescue Boom
          nil
        end
        returned
        ended
        show(1)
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
        [[noreturn]] void failed_3(::BareRuby::aot::Object*);
        void returned_4(::BareRuby::aot::Object*);
        void ended_5(::BareRuby::aot::Object*);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_6) {
          return (self_6->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        [[noreturn]] void failed_3(::BareRuby::aot::Object* self_7) {
          ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_2(region_8);
          throw region_8;
        }
        void returned_4(::BareRuby::aot::Object* self_9) {
          {
            const std::size_t top_12 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::failed_3(self_9);
            } catch (::BareRuby::aot::Boom_1* exception_10) {
              ::BareRuby::Handling handling_11{exception_10};
              ::BareRuby::exception_top = top_12;
              return;
            }
          }
        }
        void ended_5(::BareRuby::aot::Object* self_13) {
          {
            const std::size_t top_16 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::failed_3(self_13);
            } catch (::BareRuby::aot::Boom_1* exception_14) {
              ::BareRuby::Handling handling_15{exception_14};
              ::BareRuby::exception_top = top_16;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_17{&main_object};
              ::BareRuby::aot::returned_4(self_17);
              ::BareRuby::aot::ended_5(self_17);
              ::BareRuby::Object::show(1);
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n") }
    end
  end
end

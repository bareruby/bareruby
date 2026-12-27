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

    context "with calls whose receiver, argument or number of arguments fails for nil" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Integer
          def twice(value) = 1
          def one = 1
          def size = 1
        end
        class NilClass
          def one(value) = 2
        end
        def maybe(a) = a ? 3 : nil
        def said(value)
          show(value)
          value
        end
        def receiver(a)
          maybe(a).twice(said(2))
        rescue NoMethodError
          5
        end
        def argument(a)
          show(maybe(a))
          6
        rescue TypeError
          7
        end
        def number(a)
          maybe(a).one
        rescue ArgumentError
          7
        end
        show(receiver(true))
        show(receiver(false))
        show(argument(true))
        show(argument(false))
        show(number(true))
        show(number(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct TypeError_2;
        struct ArgumentError_3;
        struct Object {};
        struct NoMethodError_1 {};
        struct TypeError_2 {};
        struct ArgumentError_3 {};
        [[noreturn]] void fail_NoMethodError_4();
        [[noreturn]] void fail_TypeError_5();
        [[noreturn]] void fail_ArgumentError_6();
        void initialize_7(::BareRuby::aot::NoMethodError_1*);
        void initialize_8(::BareRuby::aot::TypeError_2*);
        void initialize_9(::BareRuby::aot::ArgumentError_3*);
        int32_t twice_10(int32_t, int32_t);
        int32_t one_11(int32_t);
        ::BareRuby::Nilable<int32_t> maybe_12(::BareRuby::aot::Object*, bool);
        int32_t said_13(::BareRuby::aot::Object*, int32_t);
        int32_t receiver_14(::BareRuby::aot::Object*, bool);
        int32_t argument_15(::BareRuby::aot::Object*, bool);
        int32_t number_16(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_NoMethodError_4() {
          ::BareRuby::aot::NoMethodError_1* region_17 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_17);
          throw region_17;
        }
        [[noreturn]] void fail_TypeError_5() {
          ::BareRuby::aot::TypeError_2* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_18);
          throw region_18;
        }
        [[noreturn]] void fail_ArgumentError_6() {
          ::BareRuby::aot::ArgumentError_3* region_19 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_9(region_19);
          throw region_19;
        }
        void initialize_7(::BareRuby::aot::NoMethodError_1* self_20) {
        }
        void initialize_8(::BareRuby::aot::TypeError_2* self_21) {
        }
        void initialize_9(::BareRuby::aot::ArgumentError_3* self_22) {
        }
        int32_t twice_10(int32_t self_23, int32_t value_24) {
          return 1;
        }
        int32_t one_11(int32_t self_25) {
          return 1;
        }
        ::BareRuby::Nilable<int32_t> maybe_12(::BareRuby::aot::Object* self_26, bool a_27) {
          if (a_27) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t said_13(::BareRuby::aot::Object* self_28, int32_t value_29) {
          ::BareRuby::Object::show(value_29);
          return value_29;
        }
        int32_t receiver_14(::BareRuby::aot::Object* self_30, bool a_31) {
          ::BareRuby::Nilable<int32_t> arg_32{};
          int32_t arg_33{};
          int32_t value_36{};
          {
            const std::size_t top_37 = ::BareRuby::exception_top;
            try {
              return (arg_32 = ::BareRuby::aot::maybe_12(self_30, a_31), arg_33 = ::BareRuby::aot::said_13(self_30, \
        2), (arg_32.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_4()), \
        ::BareRuby::aot::twice_10(arg_32.value, arg_33));
            } catch (::BareRuby::aot::NoMethodError_1* exception_34) {
              ::BareRuby::Handling handling_35{exception_34};
              value_36 = 5;
              ::BareRuby::exception_top = top_37;
              return value_36;
            }
          }
        }
        int32_t argument_15(::BareRuby::aot::Object* self_38, bool a_39) {
          ::BareRuby::Nilable<int32_t> arg_40{};
          int32_t value_43{};
          {
            const std::size_t top_44 = ::BareRuby::exception_top;
            try {
              (arg_40 = ::BareRuby::aot::maybe_12(self_38, a_39), (arg_40.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_40.value)) : ::BareRuby::aot::fail_TypeError_5()));
              return 6;
            } catch (::BareRuby::aot::TypeError_2* exception_41) {
              ::BareRuby::Handling handling_42{exception_41};
              value_43 = 7;
              ::BareRuby::exception_top = top_44;
              return value_43;
            }
          }
        }
        int32_t number_16(::BareRuby::aot::Object* self_45, bool a_46) {
          ::BareRuby::Nilable<int32_t> arg_47{};
          int32_t value_50{};
          {
            const std::size_t top_51 = ::BareRuby::exception_top;
            try {
              return (arg_47 = ::BareRuby::aot::maybe_12(self_45, a_46), (arg_47.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_ArgumentError_6()), ::BareRuby::aot::one_11(arg_47.value));
            } catch (::BareRuby::aot::ArgumentError_3* exception_48) {
              ::BareRuby::Handling handling_49{exception_48};
              value_50 = 7;
              ::BareRuby::exception_top = top_51;
              return value_50;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_52{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::receiver_14(self_52, true));
              ::BareRuby::Object::show(::BareRuby::aot::receiver_14(self_52, false));
              ::BareRuby::Object::show(::BareRuby::aot::argument_15(self_52, true));
              ::BareRuby::Object::show(::BareRuby::aot::argument_15(self_52, false));
              ::BareRuby::Object::show(::BareRuby::aot::number_16(self_52, true));
              ::BareRuby::Object::show(::BareRuby::aot::number_16(self_52, false));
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
        2 0
        1 0
        2 0
        5 0
        3 0
        6 0
        7 0
        1 0
        7 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a safe navigation call and an attribute write that fail" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Pin
          attr_writer :level
          def add(value) = value
        end
        def pin(a) = a ? Pin.new : nil
        def said(value)
          show(value)
          value
        end
        def number(a)
          pin(a)&.add(said(3), 4)
          1
        rescue ArgumentError
          5
        end
        def written(a)
          pin(a).level = said(3)
          2
        rescue NoMethodError
          6
        end
        show(number(false))
        show(number(true))
        show(written(true))
        show(written(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct ArgumentError_2;
        struct NoMethodError_3;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> level{};
        };
        struct ArgumentError_2 {};
        struct NoMethodError_3 {};
        [[noreturn]] void fail_ArgumentError_4();
        [[noreturn]] void fail_NoMethodError_5();
        void initialize_6(::BareRuby::aot::Pin_1*);
        void initialize_7(::BareRuby::aot::ArgumentError_2*);
        void initialize_8(::BareRuby::aot::NoMethodError_3*);
        ::BareRuby::aot::Pin_1* new_9(::BareRuby::aot::Pin_1*);
        int32_t level_set_10(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
        int32_t said_12(::BareRuby::aot::Object*, int32_t);
        int32_t number_13(::BareRuby::aot::Object*, bool);
        int32_t written_14(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_ArgumentError_4() {
          ::BareRuby::aot::ArgumentError_2* region_15 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_15);
          throw region_15;
        }
        [[noreturn]] void fail_NoMethodError_5() {
          ::BareRuby::aot::NoMethodError_3* region_16 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_16);
          throw region_16;
        }
        void initialize_6(::BareRuby::aot::Pin_1* self_17) {
        }
        void initialize_7(::BareRuby::aot::ArgumentError_2* self_18) {
        }
        void initialize_8(::BareRuby::aot::NoMethodError_3* self_19) {
        }
        ::BareRuby::aot::Pin_1* new_9(::BareRuby::aot::Pin_1* region_20) {
          *region_20 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_20);
          return region_20;
        }
        int32_t level_set_10(::BareRuby::aot::Pin_1* self_21, int32_t forwarded_22) {
          return (self_21->level = ::BareRuby::Nilable<int32_t>{true, forwarded_22}).value;
        }
        ::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object* self_23, ::BareRuby::aot::Pin_1* region_24, bool a_25) {
          if (a_25) {
            return ::BareRuby::aot::new_9(region_24);
          } else {
            return nullptr;
          }
        }
        int32_t said_12(::BareRuby::aot::Object* self_26, int32_t value_27) {
          ::BareRuby::Object::show(value_27);
          return value_27;
        }
        int32_t number_13(::BareRuby::aot::Object* self_28, bool a_29) {
          ::BareRuby::aot::Pin_1* arg_31{};
          int32_t value_34{};
          {
            const std::size_t top_35 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_30{};
              arg_31 = ::BareRuby::aot::pin_11(self_28, &region_30, a_29);
              if (arg_31 != nullptr) {
                ::BareRuby::aot::said_12(self_28, 3);
                ::BareRuby::aot::fail_ArgumentError_4();
              }
              return 1;
            } catch (::BareRuby::aot::ArgumentError_2* exception_32) {
              ::BareRuby::Handling handling_33{exception_32};
              value_34 = 5;
              ::BareRuby::exception_top = top_35;
              return value_34;
            }
          }
        }
        int32_t written_14(::BareRuby::aot::Object* self_36, bool a_37) {
          ::BareRuby::aot::Pin_1* arg_39{};
          int32_t arg_40{};
          int32_t value_43{};
          {
            const std::size_t top_44 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_38{};
              (arg_39 = ::BareRuby::aot::pin_11(self_36, &region_38, a_37), arg_40 = ::BareRuby::aot::said_12(self_36, \
        3), (arg_39 != nullptr ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_5()), \
        ::BareRuby::aot::level_set_10(arg_39, arg_40));
              return 2;
            } catch (::BareRuby::aot::NoMethodError_3* exception_41) {
              ::BareRuby::Handling handling_42{exception_41};
              value_43 = 6;
              ::BareRuby::exception_top = top_44;
              return value_43;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_45{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::number_13(self_45, false));
              ::BareRuby::Object::show(::BareRuby::aot::number_13(self_45, true));
              ::BareRuby::Object::show(::BareRuby::aot::written_14(self_45, true));
              ::BareRuby::Object::show(::BareRuby::aot::written_14(self_45, false));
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
        3 0
        5 0
        3 0
        2 0
        3 0
        6 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with calls with a block that are expanded and whose receiver is nil" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Pin
          def add(value, other = Pin.said(9))
            yield(value)
          end
          def self.said(value)
            Object.new.said(value)
          end
          def nothing(value)
          end
        end
        class Object
          def said(value)
            show(value)
            value
          end
        end
        def pin(a) = a ? Pin.new : nil
        def added(a)
          pin(a).add(said(2)) { |value| value ? 4 : 5 }
        rescue NoMethodError
          5
        end
        def empty(a)
          pin(a).nothing(said(2)) { |value| value }
          1
        rescue NoMethodError
          5
        end
        show(added(true))
        show(added(false))
        show(empty(true))
        show(empty(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct NoMethodError_2;
        struct Object {};
        struct Pin_1 {};
        struct NoMethodError_2 {};
        [[noreturn]] void fail_NoMethodError_3();
        void initialize_4(::BareRuby::aot::Pin_1*);
        void initialize_5(::BareRuby::aot::Object*);
        void initialize_6(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::aot::Pin_1* new_7(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Object* new_8(::BareRuby::aot::Object*);
        int32_t said_9(int32_t);
        int32_t said_10(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
        int32_t added_12(::BareRuby::aot::Object*, bool);
        int32_t empty_13(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_NoMethodError_3() {
          ::BareRuby::aot::NoMethodError_2* region_14 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_14);
          throw region_14;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_15) {
        }
        void initialize_5(::BareRuby::aot::Object* self_16) {
        }
        void initialize_6(::BareRuby::aot::NoMethodError_2* self_17) {
        }
        ::BareRuby::aot::Pin_1* new_7(::BareRuby::aot::Pin_1* region_18) {
          *region_18 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_18);
          return region_18;
        }
        ::BareRuby::aot::Object* new_8(::BareRuby::aot::Object* region_19) {
          *region_19 = ::BareRuby::aot::Object{};
          ::BareRuby::aot::initialize_5(region_19);
          return region_19;
        }
        int32_t said_9(int32_t value_20) {
          ::BareRuby::aot::Object* arg_22{};
          int32_t arg_23{};
          ::BareRuby::aot::Object region_21{};
          return (arg_22 = ::BareRuby::aot::new_8(&region_21), arg_23 = value_20, ::BareRuby::aot::said_10(arg_22, \
        arg_23));
        }
        int32_t said_10(::BareRuby::aot::Object* self_24, int32_t value_25) {
          ::BareRuby::Object::show(value_25);
          return value_25;
        }
        ::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object* self_26, ::BareRuby::aot::Pin_1* region_27, bool a_28) {
          if (a_28) {
            return ::BareRuby::aot::new_7(region_27);
          } else {
            return nullptr;
          }
        }
        int32_t added_12(::BareRuby::aot::Object* self_29, bool a_30) {
          ::BareRuby::aot::Pin_1* self_31{};
          int32_t value_32{};
          int32_t other_33{};
          int32_t value_34{};
          ::BareRuby::aot::Pin_1* receiver_36{};
          int32_t value_39{};
          {
            const std::size_t top_40 = ::BareRuby::exception_top;
            try {
              {
                ::BareRuby::aot::Pin_1 region_35{};
                receiver_36 = ::BareRuby::aot::pin_11(self_29, &region_35, a_30);
                self_31 = receiver_36;
                value_32 = ::BareRuby::aot::said_10(self_29, 2);
                if (!(receiver_36 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
                other_33 = ::BareRuby::aot::said_9(9);
                {
                  value_34 = value_32;
                  return 4;
                }
              }
            } catch (::BareRuby::aot::NoMethodError_2* exception_37) {
              ::BareRuby::Handling handling_38{exception_37};
              value_39 = 5;
              ::BareRuby::exception_top = top_40;
              return value_39;
            }
          }
        }
        int32_t empty_13(::BareRuby::aot::Object* self_41, bool a_42) {
          ::BareRuby::aot::Pin_1* self_43{};
          int32_t value_44{};
          ::BareRuby::aot::Pin_1* receiver_46{};
          int32_t value_49{};
          {
            const std::size_t top_50 = ::BareRuby::exception_top;
            try {
              {
                ::BareRuby::aot::Pin_1 region_45{};
                receiver_46 = ::BareRuby::aot::pin_11(self_41, &region_45, a_42);
                self_43 = receiver_46;
                value_44 = ::BareRuby::aot::said_10(self_41, 2);
                if (!(receiver_46 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
              }
              return 1;
            } catch (::BareRuby::aot::NoMethodError_2* exception_47) {
              ::BareRuby::Handling handling_48{exception_47};
              value_49 = 5;
              ::BareRuby::exception_top = top_50;
              return value_49;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_51{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::added_12(self_51, true));
              ::BareRuby::Object::show(::BareRuby::aot::added_12(self_51, false));
              ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_51, true));
              ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_51, false));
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
        2 0
        9 0
        4 0
        2 0
        5 0
        2 0
        1 0
        2 0
        5 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a raise of nil or an exception" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Boom < StandardError
          def initialize
            @code = 4
          end
          def code = @code || 0
        end
        def created(a) = a ? Boom.new : nil
        def chosen(a) = a ? Boom : nil
        def instance(a)
          Primitive.raise_exception(created(a))
        rescue Boom => e
          e.code
        rescue TypeError
          7
        end
        def class_value(a)
          Primitive.raise_exception(chosen(a))
        rescue Boom => e
          e.code
        rescue TypeError
          7
        end
        show(instance(true))
        show(instance(false))
        show(class_value(true))
        show(class_value(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Boom_1;
        struct TypeError_2;
        struct Object {};
        struct Boom_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        struct TypeError_2 {};
        [[noreturn]] void fail_TypeError_3();
        void initialize_4(::BareRuby::aot::TypeError_2*);
        ::BareRuby::aot::Boom_1* new_5(::BareRuby::aot::Boom_1*);
        int32_t initialize_6(::BareRuby::aot::Boom_1*);
        int32_t code_7(::BareRuby::aot::Boom_1*);
        ::BareRuby::aot::Boom_1* created_8(::BareRuby::aot::Object*, ::BareRuby::aot::Boom_1*, bool);
        bool chosen_9(::BareRuby::aot::Object*, bool);
        int32_t instance_10(::BareRuby::aot::Object*, bool);
        int32_t class_value_11(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_TypeError_3() {
          ::BareRuby::aot::TypeError_2* region_12 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_4(region_12);
          throw region_12;
        }
        void initialize_4(::BareRuby::aot::TypeError_2* self_13) {
        }
        ::BareRuby::aot::Boom_1* new_5(::BareRuby::aot::Boom_1* region_14) {
          *region_14 = ::BareRuby::aot::Boom_1{};
          ::BareRuby::aot::initialize_6(region_14);
          return region_14;
        }
        int32_t initialize_6(::BareRuby::aot::Boom_1* self_15) {
          return (self_15->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t code_7(::BareRuby::aot::Boom_1* self_16) {
          if (self_16->code.present) {
            return self_16->code.value;
          } else {
            return 0;
          }
        }
        ::BareRuby::aot::Boom_1* created_8(::BareRuby::aot::Object* self_17, ::BareRuby::aot::Boom_1* region_18, bool \
        a_19) {
          if (a_19) {
            return ::BareRuby::aot::new_5(region_18);
          } else {
            return nullptr;
          }
        }
        bool chosen_9(::BareRuby::aot::Object* self_20, bool a_21) {
          if (a_21) {
            return true;
          } else {
            return false;
          }
        }
        int32_t instance_10(::BareRuby::aot::Object* self_22, bool a_23) {
          ::BareRuby::aot::Boom_1* exception_25{};
          int32_t value_28{};
          int32_t value_32{};
          ::BareRuby::aot::Boom_1 region_24{};
          {
            const std::size_t top_29 = ::BareRuby::exception_top;
            try {
              exception_25 = ::BareRuby::aot::created_8(self_22, &region_24, a_23);
              if (exception_25 == nullptr) ::BareRuby::aot::fail_TypeError_3();
              if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_25) std::terminate();
              throw exception_25;
            } catch (::BareRuby::aot::Boom_1* e_26) {
              ::BareRuby::Handling handling_27{e_26};
              value_28 = ::BareRuby::aot::code_7(e_26);
              ::BareRuby::exception_top = top_29;
              return value_28;
            } catch (::BareRuby::aot::TypeError_2* exception_30) {
              ::BareRuby::Handling handling_31{exception_30};
              value_32 = 7;
              ::BareRuby::exception_top = top_29;
              return value_32;
            }
          }
        }
        int32_t class_value_11(::BareRuby::aot::Object* self_33, bool a_34) {
          int32_t value_38{};
          int32_t value_42{};
          {
            const std::size_t top_39 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Boom_1* region_35 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              if (!((::BareRuby::aot::chosen_9(self_33, a_34)))) ::BareRuby::aot::fail_TypeError_3();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_6(region_35);
              throw region_35;
            } catch (::BareRuby::aot::Boom_1* e_36) {
              ::BareRuby::Handling handling_37{e_36};
              value_38 = ::BareRuby::aot::code_7(e_36);
              ::BareRuby::exception_top = top_39;
              return value_38;
            } catch (::BareRuby::aot::TypeError_2* exception_40) {
              ::BareRuby::Handling handling_41{exception_40};
              value_42 = 7;
              ::BareRuby::exception_top = top_39;
              return value_42;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_43{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::instance_10(self_43, true));
              ::BareRuby::Object::show(::BareRuby::aot::instance_10(self_43, false));
              ::BareRuby::Object::show(::BareRuby::aot::class_value_11(self_43, true));
              ::BareRuby::Object::show(::BareRuby::aot::class_value_11(self_43, false));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4 0\n7 0\n4 0\n7 0\n") }
    end

    context "with a failure whose exception keeps an instance after its rescue clause" do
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
          def number = 8
        end
        class NoMethodError < StandardError
          def initialize = $last = Pin.new
        end
        class Integer
          def size = 1
        end
        def failed(a)
          (a ? 3 : nil).size
        rescue NoMethodError
          5
        end
        show(failed(false))
        show(failed(false))
        last = $last
        show(last ? last.number : 0)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct NoMethodError_2;
        struct Object {};
        struct Pin_1 {};
        struct NoMethodError_2 {};
        ::BareRuby::aot::Pin_1* last_10{};
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::Pin_1*);
        void initialize_4(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1*);
        int32_t number_6(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::NoMethodError_2*, ::BareRuby::aot::Pin_1*);
        int32_t size_8(int32_t);
        int32_t failed_9(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::Pin_1* region_11) {
          ::BareRuby::aot::NoMethodError_2* region_12 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_12, region_11);
          throw region_12;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_13) {
        }
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1* region_14) {
          *region_14 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_14);
          return region_14;
        }
        int32_t number_6(::BareRuby::aot::Pin_1* self_15) {
          return 8;
        }
        ::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::NoMethodError_2* self_16, ::BareRuby::aot::Pin_1* \
        region_17) {
          return (last_10 = ::BareRuby::aot::new_5(region_17));
        }
        int32_t size_8(int32_t self_18) {
          return 1;
        }
        int32_t failed_9(::BareRuby::aot::Object* self_19, ::BareRuby::aot::Pin_1* region_20, bool a_21) {
          ::BareRuby::Nilable<int32_t> arg_22{};
          int32_t value_25{};
          {
            const std::size_t top_26 = ::BareRuby::exception_top;
            try {
              return (arg_22 = (a_21 ? ::BareRuby::Nilable<int32_t>{true, 3} : ::BareRuby::Nilable<int32_t>{}), \
        (arg_22.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(region_20)), \
        ::BareRuby::aot::size_8(arg_22.value));
            } catch (::BareRuby::aot::NoMethodError_2* exception_23) {
              ::BareRuby::Handling handling_24{exception_23};
              value_25 = 5;
              ::BareRuby::exception_top = top_26;
              return value_25;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::Pin_1 region_27{};
          ::BareRuby::aot::Pin_1 region_28{};
          ::BareRuby::aot::Pin_1 region_29{};
          try {
            {
              ::BareRuby::aot::Object* self_30{&main_object};
              ::BareRuby::aot::Pin_1* last_31{};
              ::BareRuby::aot::Pin_1* arg_32{};
              ::BareRuby::Object::show(::BareRuby::aot::failed_9(self_30, &region_27, false));
              ::BareRuby::Object::show(::BareRuby::aot::failed_9(self_30, &region_28, false));
              last_31 = ::BareRuby::aot::last_10;
              ::BareRuby::Object::show((last_31 != nullptr ? (arg_32 = last_31, (arg_32 != nullptr ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(&region_29)), \
        ::BareRuby::aot::number_6(arg_32)) : 0));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5 0\n5 0\n8 0\n") }
    end

    context "with two calls to a method that reads a constant before its assignment" do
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
        class Rect
          def initialize(w)
            @w = w
          end
          def w = @w
        end
        class NameError < Exception
          def initialize
            $last = Rect.new($n)
          end
        end
        def read
          LIMIT
        rescue NameError
          0
        end
        $n = 1
        read
        first = $last
        $n = 2
        read
        second = $last
        show(first.w) if first
        show(second.w) if second
        LIMIT = 1
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n") }
    end

    context "with a call without a method for nil whose argument raises" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Boom < StandardError
          def initialize
            @code = 4
          end
          def code = @code || 0
        end
        class NilClass
          def one = 1
        end
        def called
          nil.two(Primitive.raise_exception(Boom))
        rescue Boom
          3
        end
        show(called)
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
        int32_t called_3(::BareRuby::aot::Object*);
        int32_t initialize_2(::BareRuby::aot::Boom_1* self_4) {
          return (self_4->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
        }
        int32_t called_3(::BareRuby::aot::Object* self_5) {
          int32_t value_9{};
          {
            const std::size_t top_10 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Boom_1* region_6 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_2(region_6);
              throw region_6;
            } catch (::BareRuby::aot::Boom_1* exception_7) {
              ::BareRuby::Handling handling_8{exception_7};
              value_9 = 3;
              ::BareRuby::exception_top = top_10;
              return value_9;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_11{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::called_3(self_11));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3 0\n") }
    end

    context "with an expanded call whose receiver is a class or nil" do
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
        class NoMethodError < StandardError
        end
        class TypeError < StandardError
        end
        class ArgumentError < StandardError
        end
        class Pin
          def self.each
            yield(1)
            2
          end
        end
        def chosen(a) = a ? Pin : nil
        def called(a)
          chosen(a).each { |value| show(value) }
        rescue NoMethodError
          5
        end
        show(called(true))
        show(called(false))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct Object {};
        struct NoMethodError_1 {};
        [[noreturn]] void fail_NoMethodError_2();
        void initialize_3(::BareRuby::aot::NoMethodError_1*);
        bool chosen_4(::BareRuby::aot::Object*, bool);
        int32_t called_5(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_NoMethodError_2() {
          ::BareRuby::aot::NoMethodError_1* region_6 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_3(region_6);
          throw region_6;
        }
        void initialize_3(::BareRuby::aot::NoMethodError_1* self_7) {
        }
        bool chosen_4(::BareRuby::aot::Object* self_8, bool a_9) {
          if (a_9) {
            return true;
          } else {
            return false;
          }
        }
        int32_t called_5(::BareRuby::aot::Object* self_10, bool a_11) {
          int32_t value_12{};
          bool receiver_13{};
          int32_t value_16{};
          {
            const std::size_t top_17 = ::BareRuby::exception_top;
            try {
              {
                receiver_13 = ::BareRuby::aot::chosen_4(self_10, a_11);
                if (!(receiver_13)) ::BareRuby::aot::fail_NoMethodError_2();
                {
                  value_12 = 1;
                  ::BareRuby::Object::show(value_12);
                }
                return 2;
              }
            } catch (::BareRuby::aot::NoMethodError_1* exception_14) {
              ::BareRuby::Handling handling_15{exception_14};
              value_16 = 5;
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
              ::BareRuby::Object::show(::BareRuby::aot::called_5(self_18, true));
              ::BareRuby::Object::show(::BareRuby::aot::called_5(self_18, false));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1 0\n2 0\n5 0\n") }
    end

    context "with constants and class variables read before their assignment" do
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
        class NameError < StandardError
        end
        class RuntimeError < StandardError
        end
        class Pin
          def level = @@level
          def level=(value)
            @@level = value
          end
          def replace = @@level &&= 4
        end
        def constant
          LIMIT
        rescue NameError
          5
        end
        def variable
          Pin.new.level
        rescue NameError
          6
        end
        def replaced
          Pin.new.replace
        rescue NameError
          7
        end
        show(constant)
        show(variable)
        show(replaced)
        LIMIT = 2
        Pin.new.level = 3
        show(constant)
        show(variable)
        show(replaced)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct NameError_2;
        struct Object {};
        struct Pin_1 {};
        struct NameError_2 {};
        int32_t level_13{};
        bool level_13_initialized{};
        int32_t LIMIT_14{};
        bool LIMIT_14_initialized{};
        [[noreturn]] void fail_NameError_3();
        void initialize_4(::BareRuby::aot::Pin_1*);
        void initialize_5(::BareRuby::aot::NameError_2*);
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
        int32_t level_7(::BareRuby::aot::Pin_1*);
        int32_t level_set_8(::BareRuby::aot::Pin_1*, int32_t);
        int32_t replace_9(::BareRuby::aot::Pin_1*);
        int32_t constant_10(::BareRuby::aot::Object*);
        int32_t variable_11(::BareRuby::aot::Object*);
        int32_t replaced_12(::BareRuby::aot::Object*);
        [[noreturn]] void fail_NameError_3() {
          ::BareRuby::aot::NameError_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_15);
          throw region_15;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_16) {
        }
        void initialize_5(::BareRuby::aot::NameError_2* self_17) {
        }
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_18) {
          *region_18 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_18);
          return region_18;
        }
        int32_t level_7(::BareRuby::aot::Pin_1* self_19) {
          return (level_13_initialized ? level_13 : (::BareRuby::aot::fail_NameError_3(), int32_t{}));
        }
        int32_t level_set_8(::BareRuby::aot::Pin_1* self_20, int32_t value_21) {
          return (level_13 = value_21, level_13_initialized = true, level_13);
        }
        int32_t replace_9(::BareRuby::aot::Pin_1* self_22) {
          if (!level_13_initialized) ::BareRuby::aot::fail_NameError_3();
          level_13 = 4;
          level_13_initialized = true;
          return level_13;
        }
        int32_t constant_10(::BareRuby::aot::Object* self_23) {
          int32_t value_26{};
          {
            const std::size_t top_27 = ::BareRuby::exception_top;
            try {
              return (LIMIT_14_initialized ? LIMIT_14 : (::BareRuby::aot::fail_NameError_3(), int32_t{}));
            } catch (::BareRuby::aot::NameError_2* exception_24) {
              ::BareRuby::Handling handling_25{exception_24};
              value_26 = 5;
              ::BareRuby::exception_top = top_27;
              return value_26;
            }
          }
        }
        int32_t variable_11(::BareRuby::aot::Object* self_28) {
          int32_t value_32{};
          {
            const std::size_t top_33 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_29{};
              return ::BareRuby::aot::level_7(::BareRuby::aot::new_6(&region_29));
            } catch (::BareRuby::aot::NameError_2* exception_30) {
              ::BareRuby::Handling handling_31{exception_30};
              value_32 = 6;
              ::BareRuby::exception_top = top_33;
              return value_32;
            }
          }
        }
        int32_t replaced_12(::BareRuby::aot::Object* self_34) {
          int32_t value_38{};
          {
            const std::size_t top_39 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_35{};
              return ::BareRuby::aot::replace_9(::BareRuby::aot::new_6(&region_35));
            } catch (::BareRuby::aot::NameError_2* exception_36) {
              ::BareRuby::Handling handling_37{exception_36};
              value_38 = 7;
              ::BareRuby::exception_top = top_39;
              return value_38;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_40{&main_object};
              ::BareRuby::aot::Pin_1 region_41{};
              ::BareRuby::Object::show(::BareRuby::aot::constant_10(self_40));
              ::BareRuby::Object::show(::BareRuby::aot::variable_11(self_40));
              ::BareRuby::Object::show(::BareRuby::aot::replaced_12(self_40));
              ::BareRuby::aot::LIMIT_14 = 2;
              ::BareRuby::aot::LIMIT_14_initialized = true;
              ::BareRuby::aot::level_set_8(::BareRuby::aot::new_6(&region_41), 3);
              ::BareRuby::Object::show(::BareRuby::aot::constant_10(self_40));
              ::BareRuby::Object::show(::BareRuby::aot::variable_11(self_40));
              ::BareRuby::Object::show(::BareRuby::aot::replaced_12(self_40));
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
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5 0\n6 0\n7 0\n2 0\n3 0\n4 0\n") }
    end

    context "with a class variable that a class and then its superclass assign" do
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
        class NameError < StandardError
        end
        class RuntimeError < StandardError
        end
        class Base
          def put(value) = @@level = value
        end
        class Pin < Base
          def level = @@level
          def write(value) = @@level = value
          def fill = @@level ||= 4
        end
        def said(value)
          show(value)
          value
        end
        def read
          Pin.new.level
        rescue RuntimeError
          5
        end
        def written(value)
          Pin.new.write(said(value))
        rescue RuntimeError
          6
        end
        def filled
          Pin.new.fill
        rescue RuntimeError
          7
        end
        show(written(1))
        Base.new.put(2)
        show(2)
        show(read)
        show(written(3))
        show(filled)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Base_2;
        struct RuntimeError_3;
        struct NameError_4;
        struct Object {};
        struct Pin_1 {};
        struct Base_2 {};
        struct RuntimeError_3 {};
        struct NameError_4 {};
        int32_t level_21{};
        bool level_21_initialized{};
        int32_t level_22{};
        bool level_22_initialized{};
        [[noreturn]] void fail_RuntimeError_5();
        [[noreturn]] void fail_NameError_6();
        void initialize_7(::BareRuby::aot::Pin_1*);
        void initialize_8(::BareRuby::aot::Base_2*);
        void initialize_9(::BareRuby::aot::NameError_4*);
        void initialize_10(::BareRuby::aot::RuntimeError_3*);
        ::BareRuby::aot::Pin_1* new_11(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Base_2* new_12(::BareRuby::aot::Base_2*);
        int32_t put_13(::BareRuby::aot::Base_2*, int32_t);
        int32_t level_14(::BareRuby::aot::Pin_1*);
        int32_t write_15(::BareRuby::aot::Pin_1*, int32_t);
        int32_t fill_16(::BareRuby::aot::Pin_1*);
        int32_t said_17(::BareRuby::aot::Object*, int32_t);
        int32_t read_18(::BareRuby::aot::Object*);
        int32_t written_19(::BareRuby::aot::Object*, int32_t);
        int32_t filled_20(::BareRuby::aot::Object*);
        [[noreturn]] void fail_RuntimeError_5() {
          ::BareRuby::aot::RuntimeError_3* region_23 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_10(region_23);
          throw region_23;
        }
        [[noreturn]] void fail_NameError_6() {
          ::BareRuby::aot::NameError_4* region_24 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_4>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_9(region_24);
          throw region_24;
        }
        void initialize_7(::BareRuby::aot::Pin_1* self_25) {
        }
        void initialize_8(::BareRuby::aot::Base_2* self_26) {
        }
        void initialize_9(::BareRuby::aot::NameError_4* self_27) {
        }
        void initialize_10(::BareRuby::aot::RuntimeError_3* self_28) {
        }
        ::BareRuby::aot::Pin_1* new_11(::BareRuby::aot::Pin_1* region_29) {
          *region_29 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_7(region_29);
          return region_29;
        }
        ::BareRuby::aot::Base_2* new_12(::BareRuby::aot::Base_2* region_30) {
          *region_30 = ::BareRuby::aot::Base_2{};
          ::BareRuby::aot::initialize_8(region_30);
          return region_30;
        }
        int32_t put_13(::BareRuby::aot::Base_2* self_31, int32_t value_32) {
          return (level_21 = value_32, level_21_initialized = true, level_21);
        }
        int32_t level_14(::BareRuby::aot::Pin_1* self_33) {
          return (level_22_initialized ? (level_21_initialized ? (::BareRuby::aot::fail_RuntimeError_5(), int32_t{}) : \
        level_22) : (level_21_initialized ? level_21 : (::BareRuby::aot::fail_NameError_6(), int32_t{})));
        }
        int32_t write_15(::BareRuby::aot::Pin_1* self_34, int32_t value_35) {
          int32_t assigned_36{};
          return (assigned_36 = value_35, (!(level_22_initialized && level_21_initialized) ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_RuntimeError_5()), (level_21_initialized ? static_cast<void>(level_21 = assigned_36) : \
        static_cast<void>((level_22 = assigned_36, level_22_initialized = true))), assigned_36);
        }
        int32_t fill_16(::BareRuby::aot::Pin_1* self_37) {
          int32_t assigned_38{};
          if (level_22_initialized && level_21_initialized) ::BareRuby::aot::fail_RuntimeError_5();
          if ((level_22_initialized ? true : level_21_initialized)) {
            return (level_22_initialized ? level_22 : level_21);
          } else {
            assigned_38 = 4;
            if (level_22_initialized && level_21_initialized) ::BareRuby::aot::fail_RuntimeError_5();
            if (level_21_initialized) {
              level_21 = assigned_38;
            } else {
              level_22 = assigned_38;
              level_22_initialized = true;
            }
            return assigned_38;
          }
        }
        int32_t said_17(::BareRuby::aot::Object* self_39, int32_t value_40) {
          ::BareRuby::Object::show(value_40);
          return value_40;
        }
        int32_t read_18(::BareRuby::aot::Object* self_41) {
          int32_t value_45{};
          {
            const std::size_t top_46 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_42{};
              return ::BareRuby::aot::level_14(::BareRuby::aot::new_11(&region_42));
            } catch (::BareRuby::aot::RuntimeError_3* exception_43) {
              ::BareRuby::Handling handling_44{exception_43};
              value_45 = 5;
              ::BareRuby::exception_top = top_46;
              return value_45;
            }
          }
        }
        int32_t written_19(::BareRuby::aot::Object* self_47, int32_t value_48) {
          ::BareRuby::aot::Pin_1* arg_50{};
          int32_t arg_51{};
          int32_t value_54{};
          {
            const std::size_t top_55 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_49{};
              return (arg_50 = ::BareRuby::aot::new_11(&region_49), arg_51 = ::BareRuby::aot::said_17(self_47, \
        value_48), ::BareRuby::aot::write_15(arg_50, arg_51));
            } catch (::BareRuby::aot::RuntimeError_3* exception_52) {
              ::BareRuby::Handling handling_53{exception_52};
              value_54 = 6;
              ::BareRuby::exception_top = top_55;
              return value_54;
            }
          }
        }
        int32_t filled_20(::BareRuby::aot::Object* self_56) {
          int32_t value_60{};
          {
            const std::size_t top_61 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_57{};
              return ::BareRuby::aot::fill_16(::BareRuby::aot::new_11(&region_57));
            } catch (::BareRuby::aot::RuntimeError_3* exception_58) {
              ::BareRuby::Handling handling_59{exception_58};
              value_60 = 7;
              ::BareRuby::exception_top = top_61;
              return value_60;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_62{&main_object};
              ::BareRuby::aot::Base_2 region_63{};
              ::BareRuby::Object::show(::BareRuby::aot::written_19(self_62, 1));
              ::BareRuby::aot::put_13(::BareRuby::aot::new_12(&region_63), 2);
              ::BareRuby::Object::show(2);
              ::BareRuby::Object::show(::BareRuby::aot::read_18(self_62));
              ::BareRuby::Object::show(::BareRuby::aot::written_19(self_62, 3));
              ::BareRuby::Object::show(::BareRuby::aot::filled_20(self_62));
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
        1 0
        2 0
        5 0
        3 0
        6 0
        7 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a constant that is an instance" do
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
        class NameError < StandardError
        end
        class RuntimeError < StandardError
        end
        class Pin
          def number = 3
        end
        def read
          PIN.number
        rescue NameError
          5
        end
        show(read)
        PIN = Pin.new
        show(read)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct NameError_2;
        struct Object {};
        struct Pin_1 {};
        struct NameError_2 {};
        ::BareRuby::aot::Pin_1* PIN_9{};
        bool PIN_9_initialized{};
        [[noreturn]] void fail_NameError_3();
        void initialize_4(::BareRuby::aot::Pin_1*);
        void initialize_5(::BareRuby::aot::NameError_2*);
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
        int32_t number_7(::BareRuby::aot::Pin_1*);
        int32_t read_8(::BareRuby::aot::Object*);
        [[noreturn]] void fail_NameError_3() {
          ::BareRuby::aot::NameError_2* region_10 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_10);
          throw region_10;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_11) {
        }
        void initialize_5(::BareRuby::aot::NameError_2* self_12) {
        }
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_13) {
          *region_13 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_13);
          return region_13;
        }
        int32_t number_7(::BareRuby::aot::Pin_1* self_14) {
          return 3;
        }
        int32_t read_8(::BareRuby::aot::Object* self_15) {
          int32_t value_18{};
          {
            const std::size_t top_19 = ::BareRuby::exception_top;
            try {
              return ::BareRuby::aot::number_7((PIN_9_initialized ? PIN_9 : (::BareRuby::aot::fail_NameError_3(), \
        nullptr)));
            } catch (::BareRuby::aot::NameError_2* exception_16) {
              ::BareRuby::Handling handling_17{exception_16};
              value_18 = 5;
              ::BareRuby::exception_top = top_19;
              return value_18;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::Pin_1 region_20{};
          try {
            {
              ::BareRuby::aot::Object* self_21{&main_object};
              ::BareRuby::Object::show(::BareRuby::aot::read_8(self_21));
              ::BareRuby::aot::PIN_9 = ::BareRuby::aot::new_6(&region_20);
              ::BareRuby::aot::PIN_9_initialized = true;
              ::BareRuby::Object::show(::BareRuby::aot::read_8(self_21));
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

    context "with assignments to elements before the first one and after the last one" do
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
        class IndexError < StandardError
        end
        class RangeError < StandardError
        end
        class TypeError < StandardError
        end
        class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
          def first=(value)
            Primitive.array_store(0, stepped(value))
          end
          def stepped(value)
            show(value)
            value
          end
        end
        def stored(array, index)
          array[index] = 9
          array[index] || 0
        rescue IndexError
          5
        rescue RangeError
          6
        end
        a = [1, 2]
        show(stored(a, 1))
        a[-2] = 8
        show(a[0] || 0)
        show(stored(a, -3))
        show(stored(a, 2))
        show(a[0] || 0)
        a.first = 7
        show(a[0] || 0)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "array.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct IndexError_1;
        struct RangeError_2;
        struct Object {};
        struct IndexError_1 {};
        struct RangeError_2 {};
        [[noreturn]] void fail_IndexError_3();
        [[noreturn]] void fail_RangeError_4();
        void initialize_5(::BareRuby::aot::IndexError_1*);
        void initialize_6(::BareRuby::aot::RangeError_2*);
        ::BareRuby::Nilable<int32_t> aref_7(::BareRuby::Array<int32_t>*, int32_t);
        int32_t aset_8(::BareRuby::Array<int32_t>*, int32_t, int32_t);
        int32_t first_set_9(::BareRuby::Array<int32_t>*, int32_t);
        int32_t stepped_10(::BareRuby::Array<int32_t>*, int32_t);
        int32_t stored_11(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, int32_t);
        [[noreturn]] void fail_IndexError_3() {
          ::BareRuby::aot::IndexError_1* region_12 = ::BareRuby::allocate_exception<::BareRuby::aot::IndexError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_12);
          throw region_12;
        }
        [[noreturn]] void fail_RangeError_4() {
          ::BareRuby::aot::RangeError_2* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::RangeError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_13);
          throw region_13;
        }
        void initialize_5(::BareRuby::aot::IndexError_1* self_14) {
        }
        void initialize_6(::BareRuby::aot::RangeError_2* self_15) {
        }
        ::BareRuby::Nilable<int32_t> aref_7(::BareRuby::Array<int32_t>* self_16, int32_t index_17) {
          int32_t* element_18{};
          return (element_18 = self_16->at(index_17), element_18 != nullptr ? ::BareRuby::Nilable<int32_t>{true, \
        *element_18} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t aset_8(::BareRuby::Array<int32_t>* self_19, int32_t index_20, int32_t value_21) {
          int32_t arg_22{};
          int32_t arg_23{};
          int32_t* element_24{};
          return (arg_22 = index_20, arg_23 = value_21, element_24 = self_19->at(arg_22), (element_24 != nullptr ? \
        static_cast<void>(0) : arg_22 < 0 ? ::BareRuby::aot::fail_IndexError_3() : \
        ::BareRuby::aot::fail_RangeError_4()), *element_24 = arg_23, arg_23);
        }
        int32_t first_set_9(::BareRuby::Array<int32_t>* self_25, int32_t value_26) {
          int32_t arg_27{};
          int32_t* element_28{};
          return (arg_27 = ::BareRuby::aot::stepped_10(self_25, value_26), element_28 = self_25->at(0), (element_28 != \
        nullptr ? static_cast<void>(0) : 0 < 0 ? ::BareRuby::aot::fail_IndexError_3() : \
        ::BareRuby::aot::fail_RangeError_4()), *element_28 = arg_27, arg_27);
        }
        int32_t stepped_10(::BareRuby::Array<int32_t>* self_29, int32_t value_30) {
          ::BareRuby::Object::show(value_30);
          return value_30;
        }
        int32_t stored_11(::BareRuby::aot::Object* self_31, ::BareRuby::Array<int32_t>* array_32, int32_t index_33) {
          ::BareRuby::Array<int32_t>* arg_34{};
          int32_t arg_35{};
          ::BareRuby::Array<int32_t>* arg_36{};
          int32_t arg_37{};
          ::BareRuby::Nilable<int32_t> left_38{};
          int32_t value_41{};
          int32_t value_45{};
          {
            const std::size_t top_42 = ::BareRuby::exception_top;
            try {
              (arg_34 = array_32, arg_35 = index_33, ::BareRuby::aot::aset_8(arg_34, arg_35, 9));
              if ((left_38 = (arg_36 = array_32, arg_37 = index_33, ::BareRuby::aot::aref_7(arg_36, arg_37))).present) {
                return left_38.value;
              } else {
                return 0;
              }
            } catch (::BareRuby::aot::IndexError_1* exception_39) {
              ::BareRuby::Handling handling_40{exception_39};
              value_41 = 5;
              ::BareRuby::exception_top = top_42;
              return value_41;
            } catch (::BareRuby::aot::RangeError_2* exception_43) {
              ::BareRuby::Handling handling_44{exception_43};
              value_45 = 6;
              ::BareRuby::exception_top = top_42;
              return value_45;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_46{&main_object};
              ::BareRuby::Array<int32_t>* a_47{};
              ::BareRuby::Nilable<int32_t> left_49{};
              ::BareRuby::Nilable<int32_t> left_50{};
              ::BareRuby::Nilable<int32_t> left_51{};
              ::BareRuby::ArrayRegion<int32_t, 2> region_48{};
              a_47 = region_48.assign({1, 2});
              ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, 1));
              ::BareRuby::aot::aset_8(a_47, -2, 8);
              ::BareRuby::Object::show(((left_49 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_49.value : 0));
              ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, -3));
              ::BareRuby::Object::show(::BareRuby::aot::stored_11(self_46, a_47, 2));
              ::BareRuby::Object::show(((left_50 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_50.value : 0));
              ::BareRuby::aot::first_set_9(a_47, 7);
              ::BareRuby::Object::show(((left_51 = ::BareRuby::aot::aref_7(a_47, 0)).present ? left_51.value : 0));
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
        9 0
        8 0
        5 0
        6 0
        8 0
        7 0
        7 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with reads and assignments of elements at an index that is nil" do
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
        class IndexError < StandardError
        end
        class RangeError < StandardError
        end
        class TypeError < StandardError
        end
        class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
          def first=(value)
            Primitive.array_store(0, stepped(value))
          end
          def stepped(value)
            show(value)
            value
          end
        end
        def read(array, index)
          array[index] || 0
        rescue TypeError
          5
        end
        def stored(array, index)
          array[index] = 3
          array[1] || 0
        rescue TypeError
          6
        end
        def flagged(array, index)
          array[index] ? 1 : 0
        rescue TypeError
          5
        end
        a = [1, 2]
        b = [true, false]
        show(read(a, true ? 1 : nil))
        show(read(a, false ? 1 : nil))
        show(stored(a, true ? 1 : nil))
        show(stored(a, false ? 1 : nil))
        show(flagged(b, true ? 0 : nil))
        show(flagged(b, true ? 1 : nil))
        show(flagged(b, false ? 1 : nil))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "array.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct TypeError_1;
        struct IndexError_2;
        struct RangeError_3;
        struct Object {};
        struct TypeError_1 {};
        struct IndexError_2 {};
        struct RangeError_3 {};
        [[noreturn]] void fail_TypeError_4();
        [[noreturn]] void fail_IndexError_5();
        [[noreturn]] void fail_RangeError_6();
        void initialize_7(::BareRuby::aot::TypeError_1*);
        void initialize_8(::BareRuby::aot::IndexError_2*);
        void initialize_9(::BareRuby::aot::RangeError_3*);
        ::BareRuby::Nilable<int32_t> aref_10(::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
        uint8_t aref_11(::BareRuby::Array<bool>*, ::BareRuby::Nilable<int32_t>);
        int32_t aset_12(::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>, int32_t);
        int32_t read_13(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
        int32_t stored_14(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Nilable<int32_t>);
        int32_t flagged_15(::BareRuby::aot::Object*, ::BareRuby::Array<bool>*, ::BareRuby::Nilable<int32_t>);
        [[noreturn]] void fail_TypeError_4() {
          ::BareRuby::aot::TypeError_1* region_16 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_16);
          throw region_16;
        }
        [[noreturn]] void fail_IndexError_5() {
          ::BareRuby::aot::IndexError_2* region_17 = ::BareRuby::allocate_exception<::BareRuby::aot::IndexError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_17);
          throw region_17;
        }
        [[noreturn]] void fail_RangeError_6() {
          ::BareRuby::aot::RangeError_3* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::RangeError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_9(region_18);
          throw region_18;
        }
        void initialize_7(::BareRuby::aot::TypeError_1* self_19) {
        }
        void initialize_8(::BareRuby::aot::IndexError_2* self_20) {
        }
        void initialize_9(::BareRuby::aot::RangeError_3* self_21) {
        }
        ::BareRuby::Nilable<int32_t> aref_10(::BareRuby::Array<int32_t>* self_22, ::BareRuby::Nilable<int32_t> \
        index_23) {
          ::BareRuby::Nilable<int32_t> arg_24{};
          int32_t* element_25{};
          return (arg_24 = index_23, (arg_24.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), \
        (element_25 = self_22->at(arg_24.value), element_25 != nullptr ? ::BareRuby::Nilable<int32_t>{true, \
        *element_25} : ::BareRuby::Nilable<int32_t>{}));
        }
        uint8_t aref_11(::BareRuby::Array<bool>* self_26, ::BareRuby::Nilable<int32_t> index_27) {
          ::BareRuby::Nilable<int32_t> arg_28{};
          bool* element_29{};
          return (arg_28 = index_27, (arg_28.present ? static_cast<void>(0) : ::BareRuby::aot::fail_TypeError_4()), \
        (element_29 = self_26->at(arg_28.value), element_29 != nullptr ? static_cast<uint8_t>(*element_29) : 2));
        }
        int32_t aset_12(::BareRuby::Array<int32_t>* self_30, ::BareRuby::Nilable<int32_t> index_31, int32_t value_32) {
          ::BareRuby::Nilable<int32_t> arg_33{};
          int32_t arg_34{};
          int32_t* element_35{};
          return (arg_33 = index_31, arg_34 = value_32, (arg_33.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_TypeError_4()), element_35 = self_30->at(arg_33.value), (element_35 != nullptr ? \
        static_cast<void>(0) : arg_33.value < 0 ? ::BareRuby::aot::fail_IndexError_5() : \
        ::BareRuby::aot::fail_RangeError_6()), *element_35 = arg_34, arg_34);
        }
        int32_t read_13(::BareRuby::aot::Object* self_36, ::BareRuby::Array<int32_t>* array_37, \
        ::BareRuby::Nilable<int32_t> index_38) {
          ::BareRuby::Array<int32_t>* arg_39{};
          ::BareRuby::Nilable<int32_t> arg_40{};
          ::BareRuby::Nilable<int32_t> left_41{};
          int32_t value_44{};
          {
            const std::size_t top_45 = ::BareRuby::exception_top;
            try {
              if ((left_41 = (arg_39 = array_37, arg_40 = index_38, ::BareRuby::aot::aref_10(arg_39, \
        arg_40))).present) {
                return left_41.value;
              } else {
                return 0;
              }
            } catch (::BareRuby::aot::TypeError_1* exception_42) {
              ::BareRuby::Handling handling_43{exception_42};
              value_44 = 5;
              ::BareRuby::exception_top = top_45;
              return value_44;
            }
          }
        }
        int32_t stored_14(::BareRuby::aot::Object* self_46, ::BareRuby::Array<int32_t>* array_47, \
        ::BareRuby::Nilable<int32_t> index_48) {
          ::BareRuby::Array<int32_t>* arg_49{};
          ::BareRuby::Nilable<int32_t> arg_50{};
          ::BareRuby::Nilable<int32_t> left_51{};
          int32_t value_54{};
          {
            const std::size_t top_55 = ::BareRuby::exception_top;
            try {
              (arg_49 = array_47, arg_50 = index_48, ::BareRuby::aot::aset_12(arg_49, arg_50, 3));
              if ((left_51 = ::BareRuby::aot::aref_10(array_47, ::BareRuby::Nilable<int32_t>{true, 1})).present) {
                return left_51.value;
              } else {
                return 0;
              }
            } catch (::BareRuby::aot::TypeError_1* exception_52) {
              ::BareRuby::Handling handling_53{exception_52};
              value_54 = 6;
              ::BareRuby::exception_top = top_55;
              return value_54;
            }
          }
        }
        int32_t flagged_15(::BareRuby::aot::Object* self_56, ::BareRuby::Array<bool>* array_57, \
        ::BareRuby::Nilable<int32_t> index_58) {
          ::BareRuby::Array<bool>* arg_59{};
          ::BareRuby::Nilable<int32_t> arg_60{};
          int32_t value_63{};
          {
            const std::size_t top_64 = ::BareRuby::exception_top;
            try {
              if (((arg_59 = array_57, arg_60 = index_58, ::BareRuby::aot::aref_11(arg_59, arg_60))) == 1) {
                return 1;
              } else {
                return 0;
              }
            } catch (::BareRuby::aot::TypeError_1* exception_61) {
              ::BareRuby::Handling handling_62{exception_61};
              value_63 = 5;
              ::BareRuby::exception_top = top_64;
              return value_63;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_65{&main_object};
              ::BareRuby::Array<int32_t>* a_66{};
              ::BareRuby::Array<bool>* b_67{};
              ::BareRuby::Array<int32_t>* arg_70{};
              ::BareRuby::Nilable<int32_t> arg_71{};
              ::BareRuby::Array<int32_t>* arg_72{};
              ::BareRuby::Nilable<int32_t> arg_73{};
              ::BareRuby::Array<int32_t>* arg_74{};
              ::BareRuby::Nilable<int32_t> arg_75{};
              ::BareRuby::Array<int32_t>* arg_76{};
              ::BareRuby::Nilable<int32_t> arg_77{};
              ::BareRuby::Array<bool>* arg_78{};
              ::BareRuby::Nilable<int32_t> arg_79{};
              ::BareRuby::Array<bool>* arg_80{};
              ::BareRuby::Nilable<int32_t> arg_81{};
              ::BareRuby::Array<bool>* arg_82{};
              ::BareRuby::Nilable<int32_t> arg_83{};
              ::BareRuby::ArrayRegion<int32_t, 2> region_68{};
              ::BareRuby::ArrayRegion<bool, 2> region_69{};
              a_66 = region_68.assign({1, 2});
              b_67 = region_69.assign({true, false});
              ::BareRuby::Object::show((arg_70 = a_66, arg_71 = ::BareRuby::Nilable<int32_t>{true, 1}, \
        ::BareRuby::aot::read_13(self_65, arg_70, arg_71)));
              ::BareRuby::Object::show((arg_72 = a_66, arg_73 = ::BareRuby::Nilable<int32_t>{}, \
        ::BareRuby::aot::read_13(self_65, arg_72, arg_73)));
              ::BareRuby::Object::show((arg_74 = a_66, arg_75 = ::BareRuby::Nilable<int32_t>{true, 1}, \
        ::BareRuby::aot::stored_14(self_65, arg_74, arg_75)));
              ::BareRuby::Object::show((arg_76 = a_66, arg_77 = ::BareRuby::Nilable<int32_t>{}, \
        ::BareRuby::aot::stored_14(self_65, arg_76, arg_77)));
              ::BareRuby::Object::show((arg_78 = b_67, arg_79 = ::BareRuby::Nilable<int32_t>{true, 0}, \
        ::BareRuby::aot::flagged_15(self_65, arg_78, arg_79)));
              ::BareRuby::Object::show((arg_80 = b_67, arg_81 = ::BareRuby::Nilable<int32_t>{true, 1}, \
        ::BareRuby::aot::flagged_15(self_65, arg_80, arg_81)));
              ::BareRuby::Object::show((arg_82 = b_67, arg_83 = ::BareRuby::Nilable<int32_t>{}, \
        ::BareRuby::aot::flagged_15(self_65, arg_82, arg_83)));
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
        2 0
        5 0
        3 0
        6 0
        1 0
        0 0
        5 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with ranges whose ends are numbers and not numbers" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :number, function: :number, returns: Float, parameters: { kind: Int }
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ArgumentError < StandardError
        end
        class Range
          def begin = @begin
          def end = @end
        end
        def both(a, b)
          c = a..b
          1
        rescue ArgumentError
          5
        end
        def optional(a, b)
          c = a...b
          1
        rescue ArgumentError
          5
        end
        def begun(a, b)
          c = a...b
          1
        rescue ArgumentError
          5
        end
        show(both(number(1), number(2)))
        show(both(number(0), number(2)))
        show(both(number(2), number(0)))
        show(both(1, number(0)))
        c = 1.5..2.5
        d = number(0)..
        show(2)
        show(optional(number(0), true ? 1 : nil))
        show(optional(number(0), false ? 1 : nil))
        show(begun(true ? number(1) : nil, 2))
        show(begun(true ? number(0) : nil, 2))
        show(begun(false ? number(0) : nil, 2))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct ArgumentError_2;
        struct Range_3;
        struct Range_4;
        struct Range_5;
        struct Range_6;
        struct Object {};
        struct Range_1 {
          float begin{};
          float end{};
          bool exclude_end{};
        };
        struct ArgumentError_2 {};
        struct Range_3 {
          int32_t begin{};
          float end{};
          bool exclude_end{};
        };
        struct Range_4 {
          float begin{};
          ::BareRuby::Nilable<int32_t> end{};
          bool exclude_end{};
        };
        struct Range_5 {
          ::BareRuby::Nilable<float> begin{};
          int32_t end{};
          bool exclude_end{};
        };
        struct Range_6 {
          float begin{};
          bool exclude_end{};
        };
        [[noreturn]] void fail_ArgumentError_7();
        void initialize_8(::BareRuby::aot::ArgumentError_2*);
        int32_t both_9(::BareRuby::aot::Object*, float, float);
        int32_t both_10(::BareRuby::aot::Object*, int32_t, float);
        int32_t optional_11(::BareRuby::aot::Object*, float, ::BareRuby::Nilable<int32_t>);
        int32_t begun_12(::BareRuby::aot::Object*, ::BareRuby::Nilable<float>, int32_t);
        [[noreturn]] void fail_ArgumentError_7() {
          ::BareRuby::aot::ArgumentError_2* region_13 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_13);
          throw region_13;
        }
        void initialize_8(::BareRuby::aot::ArgumentError_2* self_14) {
        }
        int32_t both_9(::BareRuby::aot::Object* self_15, float a_16, float b_17) {
          ::BareRuby::aot::Range_1* c_18{};
          float arg_20{};
          float arg_21{};
          int32_t value_24{};
          {
            const std::size_t top_25 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Range_1 region_19{};
              c_18 = (arg_20 = a_16, arg_21 = b_17, (!((arg_20 != arg_20 || arg_21 != arg_21)) ? static_cast<void>(0) \
        : ::BareRuby::aot::fail_ArgumentError_7()), &(region_19 = ::BareRuby::aot::Range_1{arg_20, arg_21, false}));
              return 1;
            } catch (::BareRuby::aot::ArgumentError_2* exception_22) {
              ::BareRuby::Handling handling_23{exception_22};
              value_24 = 5;
              ::BareRuby::exception_top = top_25;
              return value_24;
            }
          }
        }
        int32_t both_10(::BareRuby::aot::Object* self_26, int32_t a_27, float b_28) {
          ::BareRuby::aot::Range_3* c_29{};
          int32_t arg_31{};
          float arg_32{};
          int32_t value_35{};
          {
            const std::size_t top_36 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Range_3 region_30{};
              c_29 = (arg_31 = a_27, arg_32 = b_28, (!((arg_32 != arg_32)) ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_ArgumentError_7()), &(region_30 = ::BareRuby::aot::Range_3{arg_31, arg_32, false}));
              return 1;
            } catch (::BareRuby::aot::ArgumentError_2* exception_33) {
              ::BareRuby::Handling handling_34{exception_33};
              value_35 = 5;
              ::BareRuby::exception_top = top_36;
              return value_35;
            }
          }
        }
        int32_t optional_11(::BareRuby::aot::Object* self_37, float a_38, ::BareRuby::Nilable<int32_t> b_39) {
          ::BareRuby::aot::Range_4* c_40{};
          float arg_42{};
          ::BareRuby::Nilable<int32_t> arg_43{};
          int32_t value_46{};
          {
            const std::size_t top_47 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Range_4 region_41{};
              c_40 = (arg_42 = a_38, arg_43 = b_39, (!(arg_43.present && (arg_42 != arg_42)) ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_ArgumentError_7()), &(region_41 = ::BareRuby::aot::Range_4{arg_42, arg_43, true}));
              return 1;
            } catch (::BareRuby::aot::ArgumentError_2* exception_44) {
              ::BareRuby::Handling handling_45{exception_44};
              value_46 = 5;
              ::BareRuby::exception_top = top_47;
              return value_46;
            }
          }
        }
        int32_t begun_12(::BareRuby::aot::Object* self_48, ::BareRuby::Nilable<float> a_49, int32_t b_50) {
          ::BareRuby::aot::Range_5* c_51{};
          ::BareRuby::Nilable<float> arg_53{};
          int32_t arg_54{};
          int32_t value_57{};
          {
            const std::size_t top_58 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Range_5 region_52{};
              c_51 = (arg_53 = a_49, arg_54 = b_50, (!(arg_53.present && (arg_53.value != arg_53.value)) ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_7()), &(region_52 = \
        ::BareRuby::aot::Range_5{arg_53, arg_54, true}));
              return 1;
            } catch (::BareRuby::aot::ArgumentError_2* exception_55) {
              ::BareRuby::Handling handling_56{exception_55};
              value_57 = 5;
              ::BareRuby::exception_top = top_58;
              return value_57;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_59{&main_object};
              ::BareRuby::aot::Range_1* c_60{};
              ::BareRuby::aot::Range_6* d_61{};
              float arg_64{};
              float arg_65{};
              float arg_66{};
              float arg_67{};
              float arg_68{};
              float arg_69{};
              float arg_70{};
              float arg_71{};
              ::BareRuby::Nilable<int32_t> arg_72{};
              float arg_73{};
              ::BareRuby::Nilable<int32_t> arg_74{};
              ::BareRuby::aot::Range_1 region_62{};
              ::BareRuby::aot::Range_6 region_63{};
              ::BareRuby::Object::show((arg_64 = ::BareRuby::Object::number(1), arg_65 = \
        ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_59, arg_64, arg_65)));
              ::BareRuby::Object::show((arg_66 = ::BareRuby::Object::number(0), arg_67 = \
        ::BareRuby::Object::number(2), ::BareRuby::aot::both_9(self_59, arg_66, arg_67)));
              ::BareRuby::Object::show((arg_68 = ::BareRuby::Object::number(2), arg_69 = \
        ::BareRuby::Object::number(0), ::BareRuby::aot::both_9(self_59, arg_68, arg_69)));
              ::BareRuby::Object::show(::BareRuby::aot::both_10(self_59, 1, ::BareRuby::Object::number(0)));
              c_60 = &(region_62 = ::BareRuby::aot::Range_1{1.5f, 2.5f, false});
              d_61 = (arg_70 = ::BareRuby::Object::number(0), ::BareRuby::Object::show(2), &(region_63 = \
        ::BareRuby::aot::Range_6{arg_70, false}));
              ::BareRuby::Object::show((arg_71 = ::BareRuby::Object::number(0), arg_72 = \
        ::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::aot::optional_11(self_59, arg_71, arg_72)));
              ::BareRuby::Object::show((arg_73 = ::BareRuby::Object::number(0), arg_74 = \
        ::BareRuby::Nilable<int32_t>{}, ::BareRuby::aot::optional_11(self_59, arg_73, arg_74)));
              ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{true, \
        ::BareRuby::Object::number(1)}, 2));
              ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{true, \
        ::BareRuby::Object::number(0)}, 2));
              ::BareRuby::Object::show(::BareRuby::aot::begun_12(self_59, ::BareRuby::Nilable<float>{}, 2));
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
        #include <limits>
        void BareRuby::Object::show(int32_t value) {
          std::printf("%d %zu\\n", value, BareRuby::exception_top);
          std::fflush(stdout);
        }
        float BareRuby::Object::number(int32_t kind) {
          return kind == 0 ? std::numeric_limits<float>::quiet_NaN() : static_cast<float>(kind);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        1 0
        5 0
        5 0
        5 0
        2 0
        5 0
        1 0
        1 0
        5 0
        1 0
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with methods that ask for a block that no call passes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        module Kernel
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        class Object < BasicObject
          include Kernel
        end
        def ternary(n) = block_given? ? yield(n) : n
        def both(n) = block_given? && yield(n)
        def either(c) = block_given? || c
        def guard(n)
          return n unless block_given?
          yield n
        end
        def repeat(n)
          yield n while block_given?
          n
        end
        a = ternary(1)
        b = both(2)
        c = either(true)
        d = guard(3)
        e = repeat(4)
        f = block_given?
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t ternary_1(::BareRuby::aot::Object*, int32_t);
        bool both_2(::BareRuby::aot::Object*, int32_t);
        bool either_3(::BareRuby::aot::Object*, bool);
        int32_t guard_4(::BareRuby::aot::Object*, int32_t);
        int32_t repeat_5(::BareRuby::aot::Object*, int32_t);
        int32_t ternary_1(::BareRuby::aot::Object* self_6, int32_t n_7) {
          return n_7;
        }
        bool both_2(::BareRuby::aot::Object* self_8, int32_t n_9) {
          return false;
        }
        bool either_3(::BareRuby::aot::Object* self_10, bool c_11) {
          if (false) {
            return true;
          } else {
            return c_11;
          }
        }
        int32_t guard_4(::BareRuby::aot::Object* self_12, int32_t n_13) {
          return n_13;
        }
        int32_t repeat_5(::BareRuby::aot::Object* self_14, int32_t n_15) {
          return n_15;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_16{&main_object};
            int32_t a_17{};
            bool b_18{};
            bool c_19{};
            int32_t d_20{};
            int32_t e_21{};
            bool f_22{};
            a_17 = ::BareRuby::aot::ternary_1(self_16, 1);
            b_18 = ::BareRuby::aot::both_2(self_16, 2);
            c_19 = ::BareRuby::aot::either_3(self_16, true);
            d_20 = ::BareRuby::aot::guard_4(self_16, 3);
            e_21 = ::BareRuby::aot::repeat_5(self_16, 4);
            f_22 = false;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

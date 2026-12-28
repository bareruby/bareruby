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

    context "with supers that pass the parameters, no arguments and other arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Base
          def initialize(n)
            @n = n
          end
          def size(a = 7, k: 8) = a
        end
        class Bare < Base
          def size(a = 2, k: 3)
            a = 4
            super
          end
        end
        class Empty < Bare
          def size(a, k:) = super()
        end
        class Explicit < Empty
          def initialize(n, m)
            super(m)
            @m = n
          end
          def size(a, k:) = super(k, k: a)
        end
        x = Explicit.new(1, 2.5).size(5, k: 6)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Explicit_1;
        struct Object {};
        struct Explicit_1 {
          ::BareRuby::Nilable<float> n{};
          ::BareRuby::Nilable<int32_t> m{};
        };
        ::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1*, int32_t, float);
        float initialize_3(::BareRuby::aot::Explicit_1*, float);
        int32_t size_4(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
        int32_t size_5(::BareRuby::aot::Explicit_1*);
        int32_t size_6(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
        int32_t initialize_7(::BareRuby::aot::Explicit_1*, int32_t, float);
        int32_t size_8(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
        ::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1* region_9, int32_t forwarded_10, float forwarded_11) {
          int32_t arg_12{};
          float arg_13{};
          arg_12 = forwarded_10;
          arg_13 = forwarded_11;
          *region_9 = ::BareRuby::aot::Explicit_1{};
          ::BareRuby::aot::initialize_7(region_9, arg_12, arg_13);
          return region_9;
        }
        float initialize_3(::BareRuby::aot::Explicit_1* self_14, float n_15) {
          return (self_14->n = ::BareRuby::Nilable<float>{true, n_15}).value;
        }
        int32_t size_4(::BareRuby::aot::Explicit_1* self_16, int32_t a_17, int32_t k_18) {
          return a_17;
        }
        int32_t size_5(::BareRuby::aot::Explicit_1* self_19) {
          int32_t a_20{};
          int32_t k_21{};
          int32_t arg_22{};
          int32_t arg_23{};
          k_21 = 3;
          a_20 = 2;
          a_20 = 4;
          return (arg_22 = a_20, arg_23 = k_21, ::BareRuby::aot::size_4(self_19, arg_22, arg_23));
        }
        int32_t size_6(::BareRuby::aot::Explicit_1* self_24, int32_t a_25, int32_t k_26) {
          return ::BareRuby::aot::size_5(self_24);
        }
        int32_t initialize_7(::BareRuby::aot::Explicit_1* self_27, int32_t n_28, float m_29) {
          ::BareRuby::aot::initialize_3(self_27, m_29);
          return (self_27->m = ::BareRuby::Nilable<int32_t>{true, n_28}).value;
        }
        int32_t size_8(::BareRuby::aot::Explicit_1* self_30, int32_t a_31, int32_t k_32) {
          int32_t arg_33{};
          int32_t arg_34{};
          return (arg_33 = k_32, arg_34 = a_31, ::BareRuby::aot::size_6(self_30, arg_33, arg_34));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_35{&main_object};
            int32_t x_36{};
            ::BareRuby::aot::Explicit_1 region_37{};
            x_36 = ::BareRuby::aot::size_8(::BareRuby::aot::new_2(&region_37, 1, 2.5f), 5, 6);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the arguments of supers" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.pick(a, b) = b
          def self.stop(n) = n
        end
        class Memo < Base
          def self.pick(a, b)
            super(a, if b then return 4 else 3 end)
            x = super(if a then return 5 else 6 end, b)
            x ? 1 : 2
          end
          def self.stop(n) = super((nil || (return n); 0))
        end
        y = Memo.pick(false, true)
        z = Memo.stop(7)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t pick_1(bool, int32_t);
        bool pick_2(int32_t, bool);
        int32_t pick_3(bool, bool);
        ::BareRuby::Nilable<int32_t> stop_4(int32_t);
        int32_t pick_1(bool a_5, int32_t b_6) {
          return b_6;
        }
        bool pick_2(int32_t a_7, bool b_8) {
          return b_8;
        }
        int32_t pick_3(bool a_9, bool b_10) {
          bool x_11{};
          bool arg_12{};
          int32_t arg_13{};
          int32_t arg_14{};
          arg_12 = a_9;
          if (b_10) {
            return 4;
          } else {
            arg_13 = 3;
          }
          ::BareRuby::aot::pick_1(arg_12, arg_13);
          if (a_9) {
            return 5;
          } else {
            arg_14 = 6;
          }
          x_11 = ::BareRuby::aot::pick_2(arg_14, b_10);
          if (x_11) {
            return 1;
          } else {
            return 2;
          }
        }
        ::BareRuby::Nilable<int32_t> stop_4(int32_t n_15) {
          {
            return ::BareRuby::Nilable<int32_t>{true, n_15};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_16{&main_object};
            int32_t y_17{};
            ::BareRuby::Nilable<int32_t> z_18{};
            y_17 = ::BareRuby::aot::pick_3(false, true);
            z_18 = ::BareRuby::aot::stop_4(7);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers in modules and in methods of a class itself, an integer and nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module First
          def tag(n) = n
        end
        module Second
          def tag(n) = super(2)
        end
        class Kit
          extend First
          extend Second
          def self.tag(n) = super
        end
        class Integer
          include First
          include Second
          def tag(n) = super
        end
        class NilClass
          include First
          def tag(n) = super
        end
        a = Kit.tag(1)
        b = 3.tag(4)
        c = nil.tag(5)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t tag_1(int32_t);
        int32_t tag_2(int32_t, int32_t);
        int32_t tag_3(int32_t);
        int32_t tag_4(int32_t);
        int32_t tag_5(int32_t, int32_t);
        int32_t tag_6(int32_t);
        int32_t tag_7(int32_t, int32_t);
        int32_t tag_8(int32_t);
        int32_t tag_1(int32_t n_9) {
          return n_9;
        }
        int32_t tag_2(int32_t self_10, int32_t n_11) {
          return n_11;
        }
        int32_t tag_3(int32_t n_12) {
          return n_12;
        }
        int32_t tag_4(int32_t n_13) {
          return ::BareRuby::aot::tag_1(2);
        }
        int32_t tag_5(int32_t self_14, int32_t n_15) {
          return ::BareRuby::aot::tag_2(self_14, 2);
        }
        int32_t tag_6(int32_t n_16) {
          return ::BareRuby::aot::tag_4(n_16);
        }
        int32_t tag_7(int32_t self_17, int32_t n_18) {
          return ::BareRuby::aot::tag_5(self_17, n_18);
        }
        int32_t tag_8(int32_t n_19) {
          return ::BareRuby::aot::tag_3(n_19);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            int32_t a_21{};
            int32_t b_22{};
            int32_t c_23{};
            a_21 = ::BareRuby::aot::tag_6(1);
            b_22 = ::BareRuby::aot::tag_7(3, 4);
            c_23 = ::BareRuby::aot::tag_8(5);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers used as assigned values, statements, conditions and the value of an expanded block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.find(c) = (4 if c)
          def self.none(c) = nil
          def self.flag(c) = c
        end
        class Memo < Base
          def self.once = yield
          def self.find(c)
            x = super
            once { super(true) } if x
            once { x = super(true) }
            x
          end
          def self.none(c)
            super
            x = super
            c
          end
          def self.flag(c)
            while super
              c = false
            end
            super && super(true)
          end
        end
        a = Memo.find(false)
        b = Memo.none(true)
        d = Memo.flag(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> find_1(bool);
        void none_2(bool);
        bool flag_3(bool);
        ::BareRuby::Nilable<int32_t> find_4(bool);
        bool none_5(bool);
        bool flag_6(bool);
        ::BareRuby::Nilable<int32_t> find_1(bool c_7) {
          if (c_7) {
            return ::BareRuby::Nilable<int32_t>{true, 4};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        void none_2(bool c_8) {
        }
        bool flag_3(bool c_9) {
          return c_9;
        }
        ::BareRuby::Nilable<int32_t> find_4(bool c_10) {
          ::BareRuby::Nilable<int32_t> x_11{};
          x_11 = ::BareRuby::aot::find_1(c_10);
          if (x_11.present) {
            {
              {
                ::BareRuby::aot::find_1(true);
              }
            }
          }
          {
            {
              x_11 = ::BareRuby::aot::find_1(true);
            }
          }
          return x_11;
        }
        bool none_5(bool c_12) {
          ::BareRuby::aot::none_2(c_12);
          ::BareRuby::aot::none_2(c_12);
          return c_12;
        }
        bool flag_6(bool c_13) {
          while (::BareRuby::aot::flag_3(c_13)) {
            c_13 = false;
          }
          if (::BareRuby::aot::flag_3(c_13)) {
            return ::BareRuby::aot::flag_3(true);
          } else {
            return false;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_14{&main_object};
            ::BareRuby::Nilable<int32_t> a_15{};
            bool b_16{};
            bool d_17{};
            a_15 = ::BareRuby::aot::find_4(false);
            b_16 = ::BareRuby::aot::none_5(true);
            d_17 = ::BareRuby::aot::flag_6(true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a super that calls a method that stores the instance it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          attr_reader :number
          def initialize(number)
            @number = number
          end
        end
        class Led
          attr_reader :pin
          def initialize(number)
            @pin = Pin.new(number)
          end
        end
        class Blue < Led
          def initialize(number)
            super
          end
        end
        blue = Blue.new(4)
        a = blue.pin.number
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Blue_1;
        struct Pin_2;
        struct Object {};
        struct Blue_1 {
          ::BareRuby::aot::Pin_2* pin{};
        };
        struct Pin_2 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Blue_1* new_3(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
        ::BareRuby::aot::Pin_2* new_4(::BareRuby::aot::Pin_2*, int32_t);
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_2*);
        int32_t initialize_6(::BareRuby::aot::Pin_2*, int32_t);
        ::BareRuby::aot::Pin_2* pin_7(::BareRuby::aot::Blue_1*);
        ::BareRuby::aot::Pin_2* initialize_8(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
        ::BareRuby::aot::Pin_2* initialize_9(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
        ::BareRuby::aot::Blue_1* new_3(::BareRuby::aot::Blue_1* region_10, ::BareRuby::aot::Pin_2* region_11, int32_t forwarded_12) {
          *region_10 = ::BareRuby::aot::Blue_1{};
          ::BareRuby::aot::initialize_9(region_10, region_11, forwarded_12);
          return region_10;
        }
        ::BareRuby::aot::Pin_2* new_4(::BareRuby::aot::Pin_2* region_13, int32_t forwarded_14) {
          *region_13 = ::BareRuby::aot::Pin_2{};
          ::BareRuby::aot::initialize_6(region_13, forwarded_14);
          return region_13;
        }
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_2* self_15) {
          return self_15->number;
        }
        int32_t initialize_6(::BareRuby::aot::Pin_2* self_16, int32_t number_17) {
          return (self_16->number = ::BareRuby::Nilable<int32_t>{true, number_17}).value;
        }
        ::BareRuby::aot::Pin_2* pin_7(::BareRuby::aot::Blue_1* self_18) {
          return self_18->pin;
        }
        ::BareRuby::aot::Pin_2* initialize_8(::BareRuby::aot::Blue_1* self_19, ::BareRuby::aot::Pin_2* region_20, int32_t number_21) {
          return (self_19->pin = ::BareRuby::aot::new_4(region_20, number_21));
        }
        ::BareRuby::aot::Pin_2* initialize_9(::BareRuby::aot::Blue_1* self_22, ::BareRuby::aot::Pin_2* region_23, int32_t number_24) {
          return ::BareRuby::aot::initialize_8(self_22, region_23, number_24);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::aot::Blue_1* blue_26{};
            ::BareRuby::Nilable<int32_t> a_27{};
            ::BareRuby::aot::Pin_2* arg_30{};
            ::BareRuby::aot::Blue_1 region_28{};
            ::BareRuby::aot::Pin_2 region_29{};
            blue_26 = ::BareRuby::aot::new_3(&region_28, &region_29, 4);
            a_27 = (arg_30 = ::BareRuby::aot::pin_7(blue_26), (arg_30 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_5(arg_30));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers that call native methods" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Pin, a: Int, b: Int }
          Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { self: Pin, a: Int, b: nil }
          Primitive.native_def :far, function: :far, returns: Int, parameters: { a: Int64 }
          def initialize(level)
            @level = level
          end
        end
        class Led < Pin
          def add(a, b) = super
          def far(a) = super(a)
        end
        def maybe(c) = c ? 4 : nil
        def total(sum) = show(sum ? 1 : 2)
        led = Led.new(3)
        total(led.add(1, maybe(true)))
        total(led.add(1, maybe(false)))
        show(led.far(5))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Led_1;
        struct Object {};
        struct Led_1 : ::BareRuby::aot::Pin {};
        ::BareRuby::aot::Led_1* new_2(::BareRuby::aot::Led_1*, int32_t);
        int32_t initialize_3(::BareRuby::aot::Led_1*, int32_t);
        ::BareRuby::Nilable<int32_t> add_4(::BareRuby::aot::Led_1*, int32_t, ::BareRuby::Nilable<int32_t>);
        int32_t far_5(::BareRuby::aot::Led_1*, int32_t);
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object*, bool);
        void total_7(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
        ::BareRuby::aot::Led_1* new_2(::BareRuby::aot::Led_1* region_8, int32_t forwarded_9) {
          *region_8 = ::BareRuby::aot::Led_1{};
          ::BareRuby::aot::initialize_3(region_8, forwarded_9);
          return region_8;
        }
        int32_t initialize_3(::BareRuby::aot::Led_1* self_10, int32_t level_11) {
          return (self_10->level = ::BareRuby::Nilable<int32_t>{true, level_11}).value;
        }
        ::BareRuby::Nilable<int32_t> add_4(::BareRuby::aot::Led_1* self_12, int32_t a_13, \
        ::BareRuby::Nilable<int32_t> b_14) {
          int32_t arg_15{};
          ::BareRuby::Nilable<int32_t> arg_16{};
          return (arg_15 = a_13, arg_16 = b_14, (arg_16.present ? ::BareRuby::Nilable<int32_t>{true, \
        ::BareRuby::Pin::add(self_12, arg_15, arg_16.value)} : (::BareRuby::Pin::add_nil(self_12, arg_15), \
        ::BareRuby::Nilable<int32_t>{})));
        }
        int32_t far_5(::BareRuby::aot::Led_1* self_17, int32_t a_18) {
          return ::BareRuby::Pin::far(static_cast<int64_t>(a_18));
        }
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_19, bool c_20) {
          if (c_20) {
            return ::BareRuby::Nilable<int32_t>{true, 4};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        void total_7(::BareRuby::aot::Object* self_21, ::BareRuby::Nilable<int32_t> sum_22) {
          ::BareRuby::Object::show((sum_22.present ? 1 : 2));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_23{&main_object};
            ::BareRuby::aot::Led_1* led_24{};
            ::BareRuby::aot::Led_1* arg_26{};
            ::BareRuby::Nilable<int32_t> arg_27{};
            ::BareRuby::aot::Led_1* arg_28{};
            ::BareRuby::Nilable<int32_t> arg_29{};
            ::BareRuby::aot::Led_1 region_25{};
            led_24 = ::BareRuby::aot::new_2(&region_25, 3);
            ::BareRuby::aot::total_7(self_23, (arg_26 = led_24, arg_27 = ::BareRuby::aot::maybe_6(self_23, true), \
        ::BareRuby::aot::add_4(arg_26, 1, arg_27)));
            ::BareRuby::aot::total_7(self_23, (arg_28 = led_24, arg_29 = ::BareRuby::aot::maybe_6(self_23, false), \
        ::BareRuby::aot::add_4(arg_28, 1, arg_29)));
            ::BareRuby::Object::show(::BareRuby::aot::far_5(led_24, 5));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Pin::add(BareRuby::aot::Pin* self, int32_t a, int32_t b) {
          std::printf("add %d\\n", self->level.value + a + b);
          return a + b;
        }
        void BareRuby::Pin::add_nil(BareRuby::aot::Pin* self, int32_t a) {
          std::printf("add_nil %d\\n", self->level.value + a);
        }
        int32_t BareRuby::Pin::far(int64_t a) { return static_cast<int32_t>(a + 1); }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("add 8\n1\nadd_nil 4\n2\n6\n") }
    end
  end
end

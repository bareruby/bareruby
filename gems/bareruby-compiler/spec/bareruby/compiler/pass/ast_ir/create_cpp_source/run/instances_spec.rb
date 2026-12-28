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

    context "with instance variables of the top level that methods and the top level read and write" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module Config
        end
        def bump(n)
          @count = n
        end
        def count = @count
        def add(a, b) = b
        @count = 1
        @switch = true
        @switch_ = 2.5
        @kind = Config
        @none = nil
        a = count
        b = bump(4)
        c = (@rate = 2.5)
        d = @unset
        e = @switch ? 1 : 2
        f = @kind || nil
        g = add(@count, bump(5))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {
          ::BareRuby::Nilable<int32_t> count{};
          uint8_t switch_{2};
          ::BareRuby::Nilable<float> switch__{};
          bool kind{};
          ::BareRuby::Nilable<float> rate{};
        };
        int32_t bump_1(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> count_2(::BareRuby::aot::Object*);
        int32_t add_3(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, int32_t);
        int32_t bump_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
          return (self_4->count = ::BareRuby::Nilable<int32_t>{true, n_5}).value;
        }
        ::BareRuby::Nilable<int32_t> count_2(::BareRuby::aot::Object* self_6) {
          return self_6->count;
        }
        int32_t add_3(::BareRuby::aot::Object* self_7, ::BareRuby::Nilable<int32_t> a_8, int32_t b_9) {
          return b_9;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            ::BareRuby::Nilable<int32_t> a_11{};
            int32_t b_12{};
            float c_13{};
            int32_t e_14{};
            bool f_15{};
            int32_t g_16{};
            ::BareRuby::Nilable<int32_t> arg_17{};
            int32_t arg_18{};
            self_10->count = ::BareRuby::Nilable<int32_t>{true, 1};
            self_10->switch_ = static_cast<uint8_t>(true);
            self_10->switch__ = ::BareRuby::Nilable<float>{true, 2.5f};
            self_10->kind = true;
            a_11 = ::BareRuby::aot::count_2(self_10);
            b_12 = ::BareRuby::aot::bump_1(self_10, 4);
            c_13 = (self_10->rate = ::BareRuby::Nilable<float>{true, 2.5f}).value;
            if (self_10->switch_ == 1) {
              e_14 = 1;
            } else {
              e_14 = 2;
            }
            if (self_10->kind) {
              f_15 = true;
            } else {
              f_15 = false;
            }
            g_16 = (arg_17 = self_10->count, arg_18 = ::BareRuby::aot::bump_1(self_10, 5), ::BareRuby::aot::add_3(self_10, arg_17, arg_18));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with instance variables of classes and a module themselves" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Counter
          @count = 1
          @flag = true
          def self.count = @count
          def self.add(n)
            @count = n
          end
          def self.unset = @unset
        end
        class Child < Counter
          @count = 2.5
          def self.count = @count
        end
        module Config
          @kind = Counter
          def self.kind? = @kind ? true : false
        end
        a = Counter.count
        b = Counter.add(4)
        c = Child.count
        d = Counter.unset
        e = Config.kind?
        f = Counter.count
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> count_6{};
        uint8_t flag_7{2};
        ::BareRuby::Nilable<float> count_8{};
        bool kind_9{};
        ::BareRuby::Nilable<int32_t> count_1();
        int32_t add_2(int32_t);
        void unset_3();
        ::BareRuby::Nilable<float> count_4();
        bool kind_p_5();
        ::BareRuby::Nilable<int32_t> count_1() {
          return count_6;
        }
        int32_t add_2(int32_t n_10) {
          return (count_6 = ::BareRuby::Nilable<int32_t>{true, n_10}).value;
        }
        void unset_3() {
        }
        ::BareRuby::Nilable<float> count_4() {
          return count_8;
        }
        bool kind_p_5() {
          if (kind_9) {
            return true;
          } else {
            return false;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            ::BareRuby::Nilable<int32_t> a_12{};
            int32_t b_13{};
            ::BareRuby::Nilable<float> c_14{};
            bool e_15{};
            ::BareRuby::Nilable<int32_t> f_16{};
            {
              ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 1};
              ::BareRuby::aot::flag_7 = static_cast<uint8_t>(true);
            }
            {
              ::BareRuby::aot::count_8 = ::BareRuby::Nilable<float>{true, 2.5f};
            }
            {
              ::BareRuby::aot::kind_9 = true;
            }
            a_12 = ::BareRuby::aot::count_1();
            b_13 = ::BareRuby::aot::add_2(4);
            c_14 = ::BareRuby::aot::count_4();
            ::BareRuby::aot::unset_3();
            e_15 = ::BareRuby::aot::kind_p_5();
            f_16 = ::BareRuby::aot::count_1();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with instance variables of an integer and nil that are read and that only an uncalled method assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def tag = @tag
          def store(v)
            @tag = v
          end
        end
        class NilClass
          def note = @note ? 1 : 2
        end
        a = 5.tag
        b = nil.note
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        void tag_1(int32_t);
        int32_t note_2();
        void tag_1(int32_t self_3) {
        }
        int32_t note_2() {
          return 2;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int32_t b_5{};
            ::BareRuby::aot::tag_1(5);
            b_5 = ::BareRuby::aot::note_2();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a call that assigns an instance variable of an integer" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def store(v)
            @tag = v
          end
        end
        5.store(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: can't modify frozen Integer") }
    end

    context "with a call that assigns an instance variable of a Float" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Float
          def store(v) = @tag = v
        end
        2.5.store(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: can't modify frozen Float") }
    end

    context "with a call that assigns nil to an instance variable of nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class NilClass
          def clear
            @tag = nil
          end
        end
        nil.clear
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: can't modify frozen NilClass") }
    end

    context "with instances whose methods read and write their instance variables" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize
          end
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
            @switch = true
          end
          def on? = @switch
          def label = on?
        end
        module Board
          class Led
            attr_reader :level
            attr_writer :level
          end
        end
        pin = Pin.new(4)
        led = Board::Led.new
        a = pin.number
        b = led.level
        led.level = 7
        c = led.level
        d = pin.label
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Led_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
          uint8_t switch_{2};
        };
        struct Led_2 {
          ::BareRuby::Nilable<int32_t> level{};
        };
        void initialize_3(::BareRuby::aot::Led_2*);
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Led_2* new_5(::BareRuby::aot::Led_2*);
        ::BareRuby::Nilable<int32_t> number_6(::BareRuby::aot::Pin_1*);
        bool initialize_7(::BareRuby::aot::Pin_1*, int32_t);
        uint8_t on_p_8(::BareRuby::aot::Pin_1*);
        uint8_t label_9(::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> level_10(::BareRuby::aot::Led_2*);
        int32_t level_set_11(::BareRuby::aot::Led_2*, int32_t);
        void initialize_3(::BareRuby::aot::Led_2* self_12) {
        }
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1* region_13, int32_t forwarded_14) {
          *region_13 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_7(region_13, forwarded_14);
          return region_13;
        }
        ::BareRuby::aot::Led_2* new_5(::BareRuby::aot::Led_2* region_15) {
          *region_15 = ::BareRuby::aot::Led_2{};
          ::BareRuby::aot::initialize_3(region_15);
          return region_15;
        }
        ::BareRuby::Nilable<int32_t> number_6(::BareRuby::aot::Pin_1* self_16) {
          return self_16->number;
        }
        bool initialize_7(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
          self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18};
          return ((self_17->switch_ = static_cast<uint8_t>(true)) == 1);
        }
        uint8_t on_p_8(::BareRuby::aot::Pin_1* self_19) {
          return self_19->switch_;
        }
        uint8_t label_9(::BareRuby::aot::Pin_1* self_20) {
          return ::BareRuby::aot::on_p_8(self_20);
        }
        ::BareRuby::Nilable<int32_t> level_10(::BareRuby::aot::Led_2* self_21) {
          return self_21->level;
        }
        int32_t level_set_11(::BareRuby::aot::Led_2* self_22, int32_t forwarded_23) {
          return (self_22->level = ::BareRuby::Nilable<int32_t>{true, forwarded_23}).value;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_24{&main_object};
            ::BareRuby::aot::Pin_1* pin_25{};
            ::BareRuby::aot::Led_2* led_26{};
            ::BareRuby::Nilable<int32_t> a_27{};
            ::BareRuby::Nilable<int32_t> b_28{};
            ::BareRuby::Nilable<int32_t> c_29{};
            uint8_t d_30{2};
            ::BareRuby::aot::Pin_1 region_31{};
            ::BareRuby::aot::Led_2 region_32{};
            pin_25 = ::BareRuby::aot::new_4(&region_31, 4);
            led_26 = ::BareRuby::aot::new_5(&region_32);
            a_27 = ::BareRuby::aot::number_6(pin_25);
            b_28 = ::BareRuby::aot::level_10(led_26);
            ::BareRuby::aot::level_set_11(led_26, 7);
            c_29 = ::BareRuby::aot::level_10(led_26);
            d_30 = ::BareRuby::aot::label_9(pin_25);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with instances created inside arguments and conditions" do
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
          def initialize(number, on)
            @number = number
            @on = on
          end
          def on? = @on
        end
        def last(a, b) = b
        a = last(Pin.new(1, true).number, Pin.new(2, true).number)
        b = case
            when (pin = Pin.new(3, false)).on? then 1
            when pin.number then 2
            end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
          uint8_t on{2};
        };
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t, bool);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1*);
        bool initialize_4(::BareRuby::aot::Pin_1*, int32_t, bool);
        uint8_t on_p_5(::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> last_6(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, ::BareRuby::Nilable<int32_t>);
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_7, int32_t forwarded_8, bool forwarded_9) {
          int32_t arg_10{};
          bool arg_11{};
          arg_10 = forwarded_8;
          arg_11 = forwarded_9;
          *region_7 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_7, arg_10, arg_11);
          return region_7;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1* self_12) {
          return self_12->number;
        }
        bool initialize_4(::BareRuby::aot::Pin_1* self_13, int32_t number_14, bool on_15) {
          self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14};
          return ((self_13->on = static_cast<uint8_t>(on_15)) == 1);
        }
        uint8_t on_p_5(::BareRuby::aot::Pin_1* self_16) {
          return self_16->on;
        }
        ::BareRuby::Nilable<int32_t> last_6(::BareRuby::aot::Object* self_17, ::BareRuby::Nilable<int32_t> a_18, ::BareRuby::Nilable<int32_t> b_19) {
          return b_19;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            ::BareRuby::Nilable<int32_t> a_21{};
            ::BareRuby::Nilable<int32_t> b_22{};
            ::BareRuby::aot::Pin_1* pin_23{};
            ::BareRuby::aot::Pin_1 region_24{};
            ::BareRuby::Nilable<int32_t> arg_25{};
            ::BareRuby::aot::Pin_1 region_26{};
            ::BareRuby::Nilable<int32_t> arg_27{};
            ::BareRuby::aot::Pin_1 region_28{};
            a_21 = (arg_25 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_24, 1, true)), arg_27 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_26, 2, true)), ::BareRuby::aot::last_6(self_20, arg_25, arg_27));
            if ((::BareRuby::aot::on_p_5((pin_23 = ::BareRuby::aot::new_2(&region_28, 3, false)))) == 1) {
              b_22 = ::BareRuby::Nilable<int32_t>{true, 1};
            } else if ((::BareRuby::aot::number_3(pin_23)).present) {
              b_22 = ::BareRuby::Nilable<int32_t>{true, 2};
            } else {
              b_22 = ::BareRuby::Nilable<int32_t>{};
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a loop that creates an instance again from what the instance before it holds" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def same = self
        end
        class Class
          def make(pin) = Primitive.new_instance(pin.number)
        end
        class Pin
          attr_reader :mark
          attr_writer :mark
          def initialize(number)
            @number = number
          end
          def number = @number || 4
        end
        module Source
          def self.number = 6
        end
        pin = Pin.make(Source)
        a = true
        b = true
        while a
          a = b
          b = false
          pin = Pin.make(pin)
          c = pin.mark
          pin.mark = 1
        end
        d = pin.number
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "moving.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> mark{};
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Pin_1* make_2(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* make_3(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> mark_4(::BareRuby::aot::Pin_1*);
        int32_t mark_set_5(::BareRuby::aot::Pin_1*, int32_t);
        int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
        int32_t number_7(::BareRuby::aot::Pin_1*);
        int32_t number_8();
        ::BareRuby::aot::Pin_1* make_2(::BareRuby::aot::Pin_1* region_9) {
          int32_t arg_10{};
          arg_10 = ::BareRuby::aot::number_8();
          *region_9 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_9, arg_10);
          return region_9;
        }
        ::BareRuby::aot::Pin_1* make_3(::BareRuby::aot::Pin_1* region_11, ::BareRuby::aot::Pin_1* pin_12) {
          int32_t arg_13{};
          arg_13 = ::BareRuby::aot::number_7(pin_12);
          *region_11 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_11, arg_13);
          return region_11;
        }
        ::BareRuby::Nilable<int32_t> mark_4(::BareRuby::aot::Pin_1* self_14) {
          return self_14->mark;
        }
        int32_t mark_set_5(::BareRuby::aot::Pin_1* self_15, int32_t forwarded_16) {
          return (self_15->mark = ::BareRuby::Nilable<int32_t>{true, forwarded_16}).value;
        }
        int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
          return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
        }
        int32_t number_7(::BareRuby::aot::Pin_1* self_19) {
          if (self_19->number.present) {
            return self_19->number.value;
          } else {
            return 4;
          }
        }
        int32_t number_8() {
          return 6;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            ::BareRuby::aot::Pin_1* pin_21{};
            bool a_22{};
            bool b_23{};
            ::BareRuby::Nilable<int32_t> c_24{};
            int32_t d_25{};
            ::BareRuby::aot::Pin_1* arg_29{};
            std::size_t choice_30{};
            ::BareRuby::aot::Pin_1 region_26{};
            ::BareRuby::aot::Pin_1 region_27{};
            ::BareRuby::aot::Pin_1 region_28{};
            pin_21 = ::BareRuby::aot::make_2(&region_26);
            a_22 = true;
            b_23 = true;
            while (a_22) {
              a_22 = b_23;
              b_23 = false;
              arg_29 = pin_21;
              choice_30 = ::BareRuby::moving::unused({{&region_27}, {&region_28}}, {pin_21});
              pin_21 = ::BareRuby::aot::make_3(::BareRuby::moving::chosen({&region_27, &region_28}, choice_30), arg_29);
              c_24 = ::BareRuby::aot::mark_4(pin_21);
              ::BareRuby::aot::mark_set_5(pin_21, 1);
            }
            d_25 = ::BareRuby::aot::number_7(pin_21);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with values that are an instance or nil" do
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
        class NilClass
          def number = 9
        end
        def pick(c)
          pin = Pin.new(7)
          pin = nil if c
          pin&.number
        end
        def maybe(pin, c) = c ? pin : nil
        def set?(pin) = pin ? true : false
        pin = Pin.new(3)
        some = maybe(pin, true)
        a = pick(true)
        b = set?(some)
        c = some.number
        d = (some || pin).number
        some = pin
        e = some.number
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1*);
        int32_t initialize_4(::BareRuby::aot::Pin_1*, int32_t);
        int32_t number_5();
        ::BareRuby::Nilable<int32_t> pick_6(::BareRuby::aot::Object*, bool);
        ::BareRuby::aot::Pin_1* maybe_7(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
        bool set_p_8(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_9, int32_t forwarded_10) {
          *region_9 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1* self_11) {
          return self_11->number;
        }
        int32_t initialize_4(::BareRuby::aot::Pin_1* self_12, int32_t number_13) {
          return (self_12->number = ::BareRuby::Nilable<int32_t>{true, number_13}).value;
        }
        int32_t number_5() {
          return 9;
        }
        ::BareRuby::Nilable<int32_t> pick_6(::BareRuby::aot::Object* self_14, bool c_15) {
          ::BareRuby::aot::Pin_1* pin_16{};
          ::BareRuby::aot::Pin_1 region_17{};
          pin_16 = ::BareRuby::aot::new_2(&region_17, 7);
          if (c_15) {
            pin_16 = nullptr;
          }
          if (pin_16 != nullptr) {
            return ::BareRuby::aot::number_3(pin_16);
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::aot::Pin_1* maybe_7(::BareRuby::aot::Object* self_18, ::BareRuby::aot::Pin_1* pin_19, bool c_20) {
          if (c_20) {
            return pin_19;
          } else {
            return nullptr;
          }
        }
        bool set_p_8(::BareRuby::aot::Object* self_21, ::BareRuby::aot::Pin_1* pin_22) {
          if (pin_22 != nullptr) {
            return true;
          } else {
            return false;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_23{&main_object};
            ::BareRuby::aot::Pin_1* pin_24{};
            ::BareRuby::aot::Pin_1* some_25{};
            ::BareRuby::Nilable<int32_t> a_26{};
            bool b_27{};
            ::BareRuby::Nilable<int32_t> c_28{};
            ::BareRuby::Nilable<int32_t> d_29{};
            ::BareRuby::Nilable<int32_t> e_30{};
            ::BareRuby::aot::Pin_1 region_31{};
            pin_24 = ::BareRuby::aot::new_2(&region_31, 3);
            some_25 = ::BareRuby::aot::maybe_7(self_23, pin_24, true);
            a_26 = ::BareRuby::aot::pick_6(self_23, true);
            b_27 = ::BareRuby::aot::set_p_8(self_23, some_25);
            if (some_25 != nullptr) {
              c_28 = ::BareRuby::aot::number_3(some_25);
            } else {
              c_28 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::number_5()};
            }
            d_29 = ::BareRuby::aot::number_3((some_25 != nullptr ? some_25 : pin_24));
            some_25 = pin_24;
            e_30 = ::BareRuby::aot::number_3(some_25);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an instance that holds another one and variables of the class and of the top level" do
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
        module Board
          class Led
            def initialize(pin)
              @pin = pin
            end
            def number = @pin&.number
          end
        end
        class Counter
          @count = 6
          def self.count = @count
        end
        def pick(c)
          led = Board::Led.new(Pin.new(7))
          led = nil if c
          led&.number
        end
        @top = 5
        a = Pin.new(4).number
        b = pick(true)
        c = pick(false)
        d = Counter.count
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Led_2;
        struct Object {
          ::BareRuby::Nilable<int32_t> top{};
        };
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Led_2 {
          ::BareRuby::aot::Pin_1* pin{};
        };
        ::BareRuby::Nilable<int32_t> count_11{};
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Led_2* new_4(::BareRuby::aot::Led_2*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1*);
        int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::Led_2*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> number_8(::BareRuby::aot::Led_2*);
        ::BareRuby::Nilable<int32_t> count_9();
        ::BareRuby::Nilable<int32_t> pick_10(::BareRuby::aot::Object*, bool);
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_12, int32_t forwarded_13) {
          *region_12 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_12, forwarded_13);
          return region_12;
        }
        ::BareRuby::aot::Led_2* new_4(::BareRuby::aot::Led_2* region_14, ::BareRuby::aot::Pin_1* forwarded_15) {
          *region_14 = ::BareRuby::aot::Led_2{};
          ::BareRuby::aot::initialize_7(region_14, forwarded_15);
          return region_14;
        }
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1* self_16) {
          return self_16->number;
        }
        int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
          return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
        }
        ::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::Led_2* self_19, ::BareRuby::aot::Pin_1* pin_20) {
          return (self_19->pin = pin_20);
        }
        ::BareRuby::Nilable<int32_t> number_8(::BareRuby::aot::Led_2* self_21) {
          if (self_21->pin != nullptr) {
            return ::BareRuby::aot::number_5(self_21->pin);
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int32_t> count_9() {
          return count_11;
        }
        ::BareRuby::Nilable<int32_t> pick_10(::BareRuby::aot::Object* self_22, bool c_23) {
          ::BareRuby::aot::Led_2* led_24{};
          ::BareRuby::aot::Led_2 region_25{};
          ::BareRuby::aot::Pin_1 region_26{};
          led_24 = ::BareRuby::aot::new_4(&region_25, ::BareRuby::aot::new_3(&region_26, 7));
          if (c_23) {
            led_24 = nullptr;
          }
          if (led_24 != nullptr) {
            return ::BareRuby::aot::number_8(led_24);
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_27{&main_object};
            ::BareRuby::Nilable<int32_t> a_28{};
            ::BareRuby::Nilable<int32_t> b_29{};
            ::BareRuby::Nilable<int32_t> c_30{};
            ::BareRuby::Nilable<int32_t> d_31{};
            {
              ::BareRuby::aot::count_11 = ::BareRuby::Nilable<int32_t>{true, 6};
            }
            self_27->top = ::BareRuby::Nilable<int32_t>{true, 5};
            ::BareRuby::aot::Pin_1 region_32{};
            a_28 = ::BareRuby::aot::number_5(::BareRuby::aot::new_3(&region_32, 4));
            b_29 = ::BareRuby::aot::pick_10(self_27, true);
            c_30 = ::BareRuby::aot::pick_10(self_27, false);
            d_31 = ::BareRuby::aot::count_9();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arguments that return before the instance is created" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
          def maybe(n, c) = Primitive.new_instance(c ? (return nil) : n)
          def copy(pin) = Primitive.new_instance((nil || (return pin)))
        end
        class Pin
          attr_reader :number
          def initialize(number)
            @number = number
          end
        end
        def pick(c)
          pin = Pin.new(if c then return 1 else 2 end)
          pin.number
        end
        a = pick(true)
        b = Pin.maybe(5, false)
        c = Pin.copy(Pin.new(3)).number
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Pin_1* maybe_3(::BareRuby::aot::Pin_1*, int32_t, bool);
        ::BareRuby::aot::Pin_1* copy_4(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Pin_1*);
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1*);
        int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object*, bool);
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_8, int32_t forwarded_9) {
          *region_8 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_8, forwarded_9);
          return region_8;
        }
        ::BareRuby::aot::Pin_1* maybe_3(::BareRuby::aot::Pin_1* region_10, int32_t n_11, bool c_12) {
          int32_t arg_13{};
          if (c_12) {
            return nullptr;
          } else {
            arg_13 = n_11;
          }
          *region_10 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_6(region_10, arg_13);
          return region_10;
        }
        ::BareRuby::aot::Pin_1* copy_4(::BareRuby::aot::Pin_1* region_14, ::BareRuby::aot::Pin_1* pin_15) {
          {
            return pin_15;
          }
        }
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1* self_16) {
          return self_16->number;
        }
        int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
          return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
        }
        ::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object* self_19, bool c_20) {
          ::BareRuby::aot::Pin_1* pin_21{};
          int32_t arg_23{};
          ::BareRuby::aot::Pin_1 region_22{};
          if (c_20) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            arg_23 = 2;
          }
          pin_21 = ::BareRuby::aot::new_2(&region_22, arg_23);
          return ::BareRuby::aot::number_5(pin_21);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_24{&main_object};
            ::BareRuby::Nilable<int32_t> a_25{};
            ::BareRuby::aot::Pin_1* b_26{};
            ::BareRuby::Nilable<int32_t> c_27{};
            ::BareRuby::aot::Pin_1 region_28{};
            a_25 = ::BareRuby::aot::pick_7(self_24, true);
            b_26 = ::BareRuby::aot::maybe_3(&region_28, 5, false);
            ::BareRuby::aot::Pin_1 region_29{};
            ::BareRuby::aot::Pin_1 region_30{};
            c_27 = ::BareRuby::aot::number_5(::BareRuby::aot::copy_4(&region_29, ::BareRuby::aot::new_2(&region_30, 3)));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

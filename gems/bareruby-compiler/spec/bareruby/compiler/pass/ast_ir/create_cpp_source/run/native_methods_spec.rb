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

    context "with native methods that take and return integers, Floats and Bools" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :+, function: :plus_ovl_int, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :+, function: :plus_ovl_float, returns: Float, parameters: { self: Int, other: Float }
          Primitive.native_def :<=>, function: :cmp_ovl_float, returns: Int?, parameters: { self: Int, other: Float }
        end
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int, line: Bool }
        end
        a = 1 + 2
        b = a + 1.5
        c = a <=> b
        show(a + 4, true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            int32_t a_2{};
            float b_3{};
            ::BareRuby::Nilable<int32_t> c_4{};
            int32_t arg_5{};
            float arg_6{};
            a_2 = ::BareRuby::Integer::plus_ovl_int(1, 2);
            b_3 = ::BareRuby::Integer::plus_ovl_float(a_2, 1.5f);
            c_4 = (arg_5 = a_2, arg_6 = b_3, ::BareRuby::Integer::cmp_ovl_float(arg_5, arg_6));
            ::BareRuby::Object::show(::BareRuby::Integer::plus_ovl_int(a_2, 4), true);
          }
        }
      CPP

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Integer {
        int32_t plus_ovl_int(int32_t, int32_t);
        float plus_ovl_float(int32_t, float);
        ::BareRuby::Nilable<int32_t> cmp_ovl_float(int32_t, float);
        }
        namespace BareRuby::Object {
        void show(int32_t, bool);
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Integer::plus_ovl_int(int32_t self, int32_t other) { return self + other; }
        float BareRuby::Integer::plus_ovl_float(int32_t self, float other) { return self + other; }
        BareRuby::Nilable<int32_t> BareRuby::Integer::cmp_ovl_float(int32_t self, float other) {
          return {true, self < other ? -1 : self > other};
        }
        void BareRuby::Object::show(int32_t value, bool line) { std::printf(line ? "%d\\n" : "%d", value); }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp", "main.native.hpp") }
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n") }
    end

    context "with native methods that take integers wider than the receiver and the arguments" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :add, function: :add, returns: Int64, parameters: { self: Int64, other: Int64 }
          Primitive.native_def :one, function: :one, returns: Int, parameters: {}
          Primitive.native_def :low, function: :low, returns: Byte, parameters: { self: Int }
          Primitive.native_def :mask, function: :mask, returns: UInt32, parameters: { self: UInt32, other: UInt32 }
        end
        def maybe(c) = c ? 5 : nil
        a = 1.add(2)
        b = 1.one.add(2.one)
        c = maybe(true)&.add(3)
        d = 1.low
        e = d.mask(d)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_2, bool c_3) {
          if (c_3) {
            return ::BareRuby::Nilable<int32_t>{true, 5};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int64_t a_5{};
            int64_t b_6{};
            ::BareRuby::Nilable<int64_t> c_7{};
            uint8_t d_8{};
            uint32_t e_9{};
            int64_t arg_10{};
            int64_t arg_11{};
            ::BareRuby::Nilable<int32_t> arg_12{};
            uint32_t arg_13{};
            uint32_t arg_14{};
            a_5 = ::BareRuby::Integer::add(static_cast<int64_t>(1), static_cast<int64_t>(2));
            b_6 = (arg_10 = static_cast<int64_t>(::BareRuby::Integer::one()), \
        arg_11 = static_cast<int64_t>(::BareRuby::Integer::one()), ::BareRuby::Integer::add(arg_10, arg_11));
            arg_12 = ::BareRuby::aot::maybe_1(self_4, true);
            if (arg_12.present) {
              c_7 = ::BareRuby::Nilable<int64_t>{true, \
        ::BareRuby::Integer::add(static_cast<int64_t>(arg_12.value), static_cast<int64_t>(3))};
            } else {
              c_7 = ::BareRuby::Nilable<int64_t>{};
            }
            d_8 = ::BareRuby::Integer::low(1);
            e_9 = (arg_13 = static_cast<uint32_t>(d_8), arg_14 = static_cast<uint32_t>(d_8), \
        ::BareRuby::Integer::mask(arg_13, arg_14));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods that no call reaches, that a method replaces and that name a namespace" do
      let(:source) { <<~RUBY }
        module Board
          class Led
            Primitive.native_def :on, function: :on, returns: nil, parameters: { level: Int }
            Primitive.native_def :off, function: :off, namespace: "BareRuby::Board", returns: nil, parameters: {}
            Primitive.namespace = "BareRuby::Pwm"
            Primitive.native_def :dim, function: :dim, returns: Bool?, parameters: { level: Byte, state: nil }
            def on(level) = level
          end
        end
        Primitive.native_def :tick, function: :tick, returns: nil, parameters: {}
        tick
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            ::BareRuby::Object::tick();
          }
        }
      CPP

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Board::Led {
        void on(int32_t);
        }
        namespace BareRuby::Board {
        void off();
        }
        namespace BareRuby::Pwm {
        uint8_t dim(uint8_t);
        }
        namespace BareRuby::Object {
        void tick();
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods in files of the same name and in the file of the program" do
      let(:pin_source) { <<~RUBY }
        class Integer
          Primitive.native_def :high, function: :high, returns: nil, parameters: { self: Int }
        end
      RUBY
      let(:pwm_source) { <<~RUBY }
        class Integer
          Primitive.native_def :duty, function: :duty, returns: nil, parameters: { self: Int, level: Int }
        end
      RUBY
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :wait, function: :wait, returns: nil, parameters: { self: Int }
        end
        1.high
        2.duty(50)
        3.wait
      RUBY

      before do
        { "pin/led.rb" => pin_source, "pwm/led.rb" => pwm_source }.each do |path, text|
          Dir.mkdir(File.dirname(path))
          File.write(path, text)
          program = BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(path).run.result.root.programs.after.detach
          created_ast.root.programs.insert_before(program)
        end
      end

      let(:expected_includes) { "#include \"main.native.hpp\"\n#include \"led.native.hpp\"\n" }
      let(:led_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Integer {
        void high(int32_t);
        void duty(int32_t, int32_t);
        }
      CPP

      let(:expected_names) { %w[main.cpp nilable.hpp exception.hpp main.native.hpp led.native.hpp] }

      it { expect(files.keys).to match_array(expected_names) }
      it { expect(files.fetch("main.cpp")).to include(expected_includes) }
      it { expect(files.fetch("led.native.hpp")).to eq(led_header) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods whose argument is an integer or nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Bool }
          Primitive.native_def :show, function: :show_int, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        end
        class Integer
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :eq_nil, returns: Bool, parameters: { self: Int, other: nil }
          Primitive.native_def :<=>, function: :cmp_int, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<=>, function: :cmp_nil, returns: nil, parameters: { self: Int, other: nil }
          Primitive.native_def :+, function: :plus_int, returns: Int, parameters: { self: Int, other: Int }
        end
        def maybe(c) = c ? 3 : nil
        x = maybe(true)
        show(3 == x)
        show(3 == maybe(false))
        show(3 <=> x)
        show(3 <=> maybe(false))
        show(3 + x)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_2, bool c_3) {
          if (c_3) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            ::BareRuby::Nilable<int32_t> x_5{};
            ::BareRuby::Nilable<int32_t> arg_6{};
            ::BareRuby::Nilable<int32_t> arg_7{};
            ::BareRuby::Nilable<int32_t> arg_8{};
            ::BareRuby::Nilable<int32_t> arg_9{};
            ::BareRuby::Nilable<int32_t> arg_10{};
            ::BareRuby::Nilable<int32_t> arg_11{};
            ::BareRuby::Nilable<int32_t> arg_12{};
            x_5 = ::BareRuby::aot::maybe_1(self_4, true);
            ::BareRuby::Object::show((arg_6 = x_5, (arg_6.present ? ::BareRuby::Integer::eq_int(3, arg_6.value) \
        : ::BareRuby::Integer::eq_nil(3))));
            ::BareRuby::Object::show((arg_7 = ::BareRuby::aot::maybe_1(self_4, false), (arg_7.present ? \
        ::BareRuby::Integer::eq_int(3, arg_7.value) : ::BareRuby::Integer::eq_nil(3))));
            (arg_9 = (arg_8 = x_5, (arg_8.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::cmp_int(3, \
        arg_8.value)} : (::BareRuby::Integer::cmp_nil(3), ::BareRuby::Nilable<int32_t>{}))), (arg_9.present ? \
        static_cast<void>(::BareRuby::Object::show_int(arg_9.value)) \
        : static_cast<void>(::BareRuby::Object::show_nil())));
            (arg_11 = (arg_10 = ::BareRuby::aot::maybe_1(self_4, false), (arg_10.present ? \
        ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::cmp_int(3, arg_10.value)} \
        : (::BareRuby::Integer::cmp_nil(3), ::BareRuby::Nilable<int32_t>{}))), (arg_11.present ? \
        static_cast<void>(::BareRuby::Object::show_int(arg_11.value)) \
        : static_cast<void>(::BareRuby::Object::show_nil())));
            ::BareRuby::Object::show_int((arg_12 = x_5, (arg_12.present ? ::BareRuby::Integer::plus_int(3, \
        arg_12.value) : (std::terminate(), int32_t{}))));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(bool value) { std::puts(value ? "true" : "false"); }
        void BareRuby::Object::show_int(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::puts("nil"); }
        bool BareRuby::Integer::eq_int(int32_t self, int32_t other) { return self == other; }
        bool BareRuby::Integer::eq_nil(int32_t) { return false; }
        int32_t BareRuby::Integer::cmp_int(int32_t self, int32_t other) { return (self > other) - (self < other); }
        void BareRuby::Integer::cmp_nil(int32_t) {}
        int32_t BareRuby::Integer::plus_int(int32_t self, int32_t other) { return self + other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("true\nfalse\n0\nnil\n6\n") }
    end

    context "with native methods of which two arguments may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :pick, function: :int_int, returns: Int, parameters: { a: Int, b: Bool }
          Primitive.native_def :pick, function: :nil_int, returns: Int, parameters: { a: nil, b: Bool }
          Primitive.native_def :pick, function: :nil_nil, returns: Int, parameters: { a: nil, b: nil }
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        def number(c) = c ? 1 : nil
        def flag(c) = c ? false : nil
        show(pick(number(true), flag(true)))
        show(pick(number(false), flag(true)))
        show(pick(number(false), flag(false)))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> number_1(::BareRuby::aot::Object*, bool);
        uint8_t flag_2(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> number_1(::BareRuby::aot::Object* self_3, bool c_4) {
          if (c_4) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        uint8_t flag_2(::BareRuby::aot::Object* self_5, bool c_6) {
          if (c_6) {
            return static_cast<uint8_t>(false);
          } else {
            return 2;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_7{&main_object};
            ::BareRuby::Nilable<int32_t> arg_8{};
            uint8_t arg_9{};
            ::BareRuby::Nilable<int32_t> arg_10{};
            uint8_t arg_11{};
            ::BareRuby::Nilable<int32_t> arg_12{};
            uint8_t arg_13{};
            ::BareRuby::Object::show((arg_8 = ::BareRuby::aot::number_1(self_7, true), arg_9 = \
        ::BareRuby::aot::flag_2(self_7, true), (arg_8.present || arg_9 != 2 ? (arg_9 != 2 ? (arg_8.present ? \
        ::BareRuby::Object::int_int(arg_8.value, arg_9 == 1) : ::BareRuby::Object::nil_int(arg_9 == 1)) : \
        (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
            ::BareRuby::Object::show((arg_10 = ::BareRuby::aot::number_1(self_7, false), arg_11 = \
        ::BareRuby::aot::flag_2(self_7, true), (arg_10.present || arg_11 != 2 ? (arg_11 != 2 ? (arg_10.present ? \
        ::BareRuby::Object::int_int(arg_10.value, arg_11 == 1) : ::BareRuby::Object::nil_int(arg_11 == 1)) : \
        (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
            ::BareRuby::Object::show((arg_12 = ::BareRuby::aot::number_1(self_7, false), arg_13 = \
        ::BareRuby::aot::flag_2(self_7, false), (arg_12.present || arg_13 != 2 ? (arg_13 != 2 ? (arg_12.present ? \
        ::BareRuby::Object::int_int(arg_12.value, arg_13 == 1) : ::BareRuby::Object::nil_int(arg_13 == 1)) : \
        (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Object::int_int(int32_t a, bool b) { return a * 10 + b; }
        int32_t BareRuby::Object::nil_int(bool b) { return 20 + b; }
        int32_t BareRuby::Object::nil_nil() { return 30; }
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n20\n30\n") }
    end

    context "with native methods whose receiver and argument may both be nil and an attribute that takes nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :level=, function: :level, returns: nil, parameters: { value: Int }
          Primitive.native_def :level=, function: :level_nil, returns: Bool, parameters: { value: nil }
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Bool }
        end
        class NilClass
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
        end
        class Integer
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :eq_nil, returns: Bool, parameters: { self: Int, other: nil }
        end
        def maybe(c) = c ? 3 : nil
        x = maybe(true)
        show(x == maybe(true))
        show(x == maybe(false))
        show(maybe(false) == x)
        x&.==(maybe(true))
        y = (self.level = maybe(false))
        self.level = x
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_2, bool c_3) {
          if (c_3) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            ::BareRuby::Nilable<int32_t> x_5{};
            ::BareRuby::Nilable<int32_t> y_6{};
            ::BareRuby::Nilable<int32_t> arg_7{};
            ::BareRuby::Nilable<int32_t> arg_8{};
            ::BareRuby::Nilable<int32_t> arg_9{};
            ::BareRuby::Nilable<int32_t> arg_10{};
            ::BareRuby::Nilable<int32_t> arg_11{};
            ::BareRuby::Nilable<int32_t> arg_12{};
            ::BareRuby::Nilable<int32_t> arg_13{};
            ::BareRuby::Nilable<int32_t> arg_14{};
            ::BareRuby::Nilable<int32_t> arg_15{};
            ::BareRuby::Nilable<int32_t> arg_16{};
            x_5 = ::BareRuby::aot::maybe_1(self_4, true);
            ::BareRuby::Object::show((arg_7 = x_5, arg_8 = ::BareRuby::aot::maybe_1(self_4, true), (arg_7.present ? \
        (arg_8.present ? ::BareRuby::Integer::eq_int(arg_7.value, arg_8.value) \
        : ::BareRuby::Integer::eq_nil(arg_7.value)) : ::BareRuby::NilClass::eq_int(arg_8.value))));
            ::BareRuby::Object::show((arg_9 = x_5, arg_10 = ::BareRuby::aot::maybe_1(self_4, false), (arg_9.present ? \
        (arg_10.present ? ::BareRuby::Integer::eq_int(arg_9.value, arg_10.value) \
        : ::BareRuby::Integer::eq_nil(arg_9.value)) : ::BareRuby::NilClass::eq_int(arg_10.value))));
            ::BareRuby::Object::show((arg_11 = ::BareRuby::aot::maybe_1(self_4, false), arg_12 = x_5, \
        (arg_11.present ? (arg_12.present ? ::BareRuby::Integer::eq_int(arg_11.value, arg_12.value) \
        : ::BareRuby::Integer::eq_nil(arg_11.value)) : ::BareRuby::NilClass::eq_int(arg_12.value))));
            arg_13 = x_5;
            if (arg_13.present) {
              (arg_14 = ::BareRuby::aot::maybe_1(self_4, true), (arg_14.present ? \
        static_cast<uint8_t>(::BareRuby::Integer::eq_int(arg_13.value, arg_14.value)) \
        : static_cast<uint8_t>(::BareRuby::Integer::eq_nil(arg_13.value))));
            }
            y_6 = (arg_15 = ::BareRuby::aot::maybe_1(self_4, false), (arg_15.present ? \
        static_cast<void>(::BareRuby::Object::level(arg_15.value)) \
        : static_cast<void>(::BareRuby::Object::level_nil())), arg_15);
            (arg_16 = x_5, (arg_16.present ? static_cast<void>(::BareRuby::Object::level(arg_16.value)) \
        : static_cast<void>(::BareRuby::Object::level_nil())));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::level(int32_t value) { std::printf("level %d\\n", value); }
        bool BareRuby::Object::level_nil() { return std::puts("level nil") >= 0; }
        void BareRuby::Object::show(bool value) { std::puts(value ? "true" : "false"); }
        bool BareRuby::NilClass::eq_int(int32_t) { return false; }
        bool BareRuby::Integer::eq_int(int32_t self, int32_t other) { return self == other; }
        bool BareRuby::Integer::eq_nil(int32_t) { return false; }
      CPP

      let(:expected_output) { "true\nfalse\nfalse\nlevel nil\nlevel 3\n" }

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with native methods that take instances of classes in a module" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Bus
          def initialize(id)
            @id = id
          end
        end
        module Board
          class Pin
            Primitive.native_def :raise_level, function: :raise_level, returns: nil, parameters: { self: Pin, by: Int }
            Primitive.native_def :sum, function: :sum, returns: Int, parameters: { self: Pin, other: Pin }
            Primitive.native_def :sum, function: :sum_nil, returns: Int, parameters: { self: Pin, other: nil }
            Primitive.native_def :peer, function: :peer, returns: Pin, parameters: { self: Pin }
            def initialize(level, bus)
              @level = level
              @bus = bus
              @switch = nil
            end

            def level = @level
          end
        end
        def maybe(pin, c) = c ? pin : nil
        pin = Board::Pin.new(3, Bus.new(1))
        pin.raise_level(4)
        show(pin.level)
        show(pin.sum(Board::Pin.new(5, Bus.new(2))))
        show(pin.sum(maybe(pin, true)))
        show(pin.sum(maybe(pin, false)))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Bus_1;
        struct Object {};
        struct Bus_1 {
          ::BareRuby::Nilable<int32_t> id{};
        };
        ::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1*, int32_t);
        ::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
        int32_t initialize_4(::BareRuby::aot::Bus_1*, int32_t);
        void initialize_5(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
        ::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin*);
        ::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object*, ::BareRuby::aot::Board::Pin*, bool);
        ::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1* region_8, int32_t forwarded_9) {
          *region_8 = ::BareRuby::aot::Bus_1{};
          ::BareRuby::aot::initialize_4(region_8, forwarded_9);
          return region_8;
        }
        ::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin* region_10, int32_t forwarded_11, \
        ::BareRuby::aot::Bus_1* forwarded_12) {
          int32_t arg_13{};
          ::BareRuby::aot::Bus_1* arg_14{};
          arg_13 = forwarded_11;
          arg_14 = forwarded_12;
          *region_10 = ::BareRuby::aot::Board::Pin{};
          ::BareRuby::aot::initialize_5(region_10, arg_13, arg_14);
          return region_10;
        }
        int32_t initialize_4(::BareRuby::aot::Bus_1* self_15, int32_t id_16) {
          return (self_15->id = ::BareRuby::Nilable<int32_t>{true, id_16}).value;
        }
        void initialize_5(::BareRuby::aot::Board::Pin* self_17, int32_t level_18, ::BareRuby::aot::Bus_1* bus_19) {
          self_17->level = ::BareRuby::Nilable<int32_t>{true, level_18};
          self_17->bus = bus_19;
        }
        ::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin* self_20) {
          return self_20->level;
        }
        ::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object* self_21, ::BareRuby::aot::Board::Pin* pin_22, \
        bool c_23) {
          if (c_23) {
            return pin_22;
          } else {
            return nullptr;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_24{&main_object};
            ::BareRuby::aot::Board::Pin* pin_25{};
            ::BareRuby::Nilable<int32_t> arg_28{};
            ::BareRuby::aot::Board::Pin* arg_29{};
            ::BareRuby::aot::Bus_1 region_30{};
            ::BareRuby::aot::Board::Pin region_31{};
            ::BareRuby::aot::Board::Pin* arg_32{};
            ::BareRuby::aot::Board::Pin* arg_33{};
            ::BareRuby::aot::Board::Pin* arg_34{};
            ::BareRuby::aot::Board::Pin* arg_35{};
            ::BareRuby::aot::Board::Pin* arg_36{};
            ::BareRuby::aot::Board::Pin region_26{};
            ::BareRuby::aot::Bus_1 region_27{};
            pin_25 = ::BareRuby::aot::new_3(&region_26, 3, ::BareRuby::aot::new_2(&region_27, 1));
            ::BareRuby::Board::Pin::raise_level(pin_25, 4);
            (arg_28 = ::BareRuby::aot::level_6(pin_25), (arg_28.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_28.value)) : std::terminate()));
            ::BareRuby::Object::show((arg_29 = pin_25, arg_32 = ::BareRuby::aot::new_3(&region_31, 5, \
        ::BareRuby::aot::new_2(&region_30, 2)), ::BareRuby::Board::Pin::sum(arg_29, arg_32)));
            ::BareRuby::Object::show((arg_33 = pin_25, arg_34 = ::BareRuby::aot::maybe_7(self_24, pin_25, true), \
        (arg_34 != nullptr ? ::BareRuby::Board::Pin::sum(arg_33, arg_34) : ::BareRuby::Board::Pin::sum_nil(arg_33))));
            ::BareRuby::Object::show((arg_35 = pin_25, arg_36 = ::BareRuby::aot::maybe_7(self_24, pin_25, false), \
        (arg_36 != nullptr ? ::BareRuby::Board::Pin::sum(arg_35, arg_36) : ::BareRuby::Board::Pin::sum_nil(arg_35))));
          }
        }
      CPP

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "objects.hpp"

        namespace BareRuby::Object {
        void show(int32_t);
        }
        namespace BareRuby::Board::Pin {
        void raise_level(::BareRuby::aot::Board::Pin*, int32_t);
        int32_t sum(::BareRuby::aot::Board::Pin*, ::BareRuby::aot::Board::Pin*);
        int32_t sum_nil(::BareRuby::aot::Board::Pin*);
        ::BareRuby::aot::Board::Pin* peer(::BareRuby::aot::Board::Pin*);
        }
      CPP

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Bus_1;
        struct Board {
          struct Pin;
        };
        struct Board::Pin {
          ::BareRuby::Nilable<int32_t> level{};
          ::BareRuby::aot::Bus_1* bus{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        using Pin = BareRuby::aot::Board::Pin;
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Board::Pin::raise_level(::Pin* self, int32_t by) { self->level.value += by; }
        int32_t BareRuby::Board::Pin::sum(::Pin* self, ::Pin* other) { return self->level.value + other->level.value; }
        int32_t BareRuby::Board::Pin::sum_nil(::Pin* self) { return -self->level.value; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n12\n14\n-7\n") }
    end

    context "with native methods that take the top level and instances that point to each other" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Object }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Wire
          Primitive.native_def :join, function: :join, returns: nil, parameters: { self: Wire, node: Node }
          def initialize(node)
            @node = node
          end
        end
        module Kit
          class Tag
            Primitive.native_def :read, function: :read, returns: Int, parameters: { self: Tag }
            def initialize(id)
              @id = id
            end
          end
        end
        class Node
          def initialize(tag, owner)
            @tag = tag
            @owner = owner
          end

          def tag=(tag)
            @tag = tag
          end
        end
        @tag = Kit::Tag.new(8)
        node = Node.new(@tag, self)
        Wire.new(node).join(node)
        show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Node;
        struct Object;
        struct Kit {
          struct Tag;
        };
        struct Object {
          ::BareRuby::aot::Kit::Tag* tag{};
        };
        struct Wire : ::BareRuby::aot::Object {
          ::BareRuby::aot::Node* node{};
        };
        struct Node : ::BareRuby::aot::Object {
          ::BareRuby::aot::Kit::Tag* tag{};
          ::BareRuby::aot::Object* owner{};
        };
        struct Kit::Tag : ::BareRuby::aot::Object {
          ::BareRuby::Nilable<int32_t> id{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::aot::Object* self) { std::printf("%d\\n", self->tag->id.value); }
        void BareRuby::Wire::join(BareRuby::aot::Wire* self, BareRuby::aot::Node* node) {
          std::puts(self->node == node ? "joined" : "apart");
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("joined\n8\n") }
    end

    context "with native methods of a class called on instances of its subclasses" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        module Named
          def name=(number)
            @name = number
          end
        end
        module Board
          class Pin
            include Named
            Primitive.native_def :sum, function: :sum, returns: Int, parameters: { self: Pin, other: Pin }
            def initialize(number)
              @number = number
            end
          end
        end
        class Led < Board::Pin
          Primitive.native_def :level, function: :level, returns: Int, parameters: { self: Led }
          def level=(level)
            @level = level
          end
        end
        class Red < Led
          def pair=(pair)
            @number = 5
            @pair = pair
          end
        end
        red = Red.new(3)
        red.name = 40
        red.level = 600
        red.pair = Led.new(7)
        show(red.sum(Board::Pin.new(1000)))
        show(red.level)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Red_1;
        struct Object {};
        struct Red_1 : ::BareRuby::aot::Led {
          ::BareRuby::aot::Led* pair{};
        };
        ::BareRuby::aot::Red_1* new_2(::BareRuby::aot::Red_1*, int32_t);
        ::BareRuby::aot::Led* new_3(::BareRuby::aot::Led*, int32_t);
        ::BareRuby::aot::Board::Pin* new_4(::BareRuby::aot::Board::Pin*, int32_t);
        int32_t name_set_5(::BareRuby::aot::Red_1*, int32_t);
        int32_t initialize_6(::BareRuby::aot::Red_1*, int32_t);
        int32_t initialize_7(::BareRuby::aot::Led*, int32_t);
        int32_t initialize_8(::BareRuby::aot::Board::Pin*, int32_t);
        int32_t level_set_9(::BareRuby::aot::Red_1*, int32_t);
        ::BareRuby::aot::Led* pair_set_10(::BareRuby::aot::Red_1*, ::BareRuby::aot::Led*);
        ::BareRuby::aot::Red_1* new_2(::BareRuby::aot::Red_1* region_11, int32_t forwarded_12) {
          *region_11 = ::BareRuby::aot::Red_1{};
          ::BareRuby::aot::initialize_6(region_11, forwarded_12);
          return region_11;
        }
        ::BareRuby::aot::Led* new_3(::BareRuby::aot::Led* region_13, int32_t forwarded_14) {
          *region_13 = ::BareRuby::aot::Led{};
          ::BareRuby::aot::initialize_7(region_13, forwarded_14);
          return region_13;
        }
        ::BareRuby::aot::Board::Pin* new_4(::BareRuby::aot::Board::Pin* region_15, int32_t forwarded_16) {
          *region_15 = ::BareRuby::aot::Board::Pin{};
          ::BareRuby::aot::initialize_8(region_15, forwarded_16);
          return region_15;
        }
        int32_t name_set_5(::BareRuby::aot::Red_1* self_17, int32_t number_18) {
          return (self_17->name = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
        }
        int32_t initialize_6(::BareRuby::aot::Red_1* self_19, int32_t number_20) {
          return (self_19->number = ::BareRuby::Nilable<int32_t>{true, number_20}).value;
        }
        int32_t initialize_7(::BareRuby::aot::Led* self_21, int32_t number_22) {
          return (self_21->number = ::BareRuby::Nilable<int32_t>{true, number_22}).value;
        }
        int32_t initialize_8(::BareRuby::aot::Board::Pin* self_23, int32_t number_24) {
          return (self_23->number = ::BareRuby::Nilable<int32_t>{true, number_24}).value;
        }
        int32_t level_set_9(::BareRuby::aot::Red_1* self_25, int32_t level_26) {
          return (self_25->level = ::BareRuby::Nilable<int32_t>{true, level_26}).value;
        }
        ::BareRuby::aot::Led* pair_set_10(::BareRuby::aot::Red_1* self_27, ::BareRuby::aot::Led* pair_28) {
          self_27->number = ::BareRuby::Nilable<int32_t>{true, 5};
          return (self_27->pair = pair_28);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_29{&main_object};
            ::BareRuby::aot::Red_1* red_30{};
            ::BareRuby::aot::Red_1* arg_33{};
            ::BareRuby::aot::Led* arg_34{};
            ::BareRuby::aot::Board::Pin* arg_35{};
            ::BareRuby::aot::Board::Pin region_36{};
            ::BareRuby::aot::Board::Pin* arg_37{};
            ::BareRuby::aot::Red_1 region_31{};
            ::BareRuby::aot::Led region_32{};
            red_30 = ::BareRuby::aot::new_2(&region_31, 3);
            ::BareRuby::aot::name_set_5(red_30, 40);
            ::BareRuby::aot::level_set_9(red_30, 600);
            (arg_33 = red_30, arg_34 = ::BareRuby::aot::new_3(&region_32, 7), ::BareRuby::aot::pair_set_10(arg_33, \
        arg_34));
            ::BareRuby::Object::show((arg_35 = red_30, arg_37 = ::BareRuby::aot::new_4(&region_36, 1000), \
        ::BareRuby::Board::Pin::sum(arg_35, arg_37)));
            ::BareRuby::Object::show(::BareRuby::Led::level(red_30));
          }
        }
      CPP

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Board {
          struct Pin;
        };
        struct Board::Pin {
          ::BareRuby::Nilable<int32_t> name{};
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Led : ::BareRuby::aot::Board::Pin {
          ::BareRuby::Nilable<int32_t> level{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Board::Pin::sum(BareRuby::aot::Board::Pin* self, BareRuby::aot::Board::Pin* other) {
          return self->number.value + self->name.value + other->number.value;
        }
        int32_t BareRuby::Led::level(BareRuby::aot::Led* self) { return self->level.value + self->number.value; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1045\n605\n") }
    end

    context "with instance variables of one name in the top level and in a subclass of a class with native methods" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Object, value: Int }
          def mark(value) = @mark = value
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          def initialize(count)
            @count = count
          end
          def count = @count
        end
        @count = 2.5
        pin = Pin.new(3)
        mark(4)
        pin.mark(5)
        pin.show(6)
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {
          ::BareRuby::Nilable<int32_t> mark{};
          ::BareRuby::Nilable<float> count{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::aot::Object* self, int32_t value) {
          std::printf("%d\\n", self->mark.value + value);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("11\n") }
    end

    context "with an instance variable of different types in the instances of a class with native methods" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          Primitive.native_def :low?, function: :low, returns: Bool, parameters: { self: Pin }
          def initialize(level)
            @level = level
          end
        end
        class Led < Pin
        end
        Pin.new(3)
        Led.new(2.5)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:11: @level has the types Int32?, Float?") }
    end
  end
end

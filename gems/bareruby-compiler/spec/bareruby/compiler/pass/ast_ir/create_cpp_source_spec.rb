# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/cpp_compiler"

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

    context "with an empty program" do
      let(:source) { "" }

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
          }
        }
      CPP

      let(:nilable_text) { <<~CPP }
        #pragma once
        namespace BareRuby {
        template <typename T>
        struct Nilable {
          bool present;
          T value;
          template <typename U>
          explicit operator Nilable<U>() const { return {present, value}; }
        };
        }
      CPP

      let(:exception_text) { <<~CPP }
        #pragma once
        #include <cstddef>
        #include <exception>
        #include <new>
        namespace BareRuby {
        alignas(std::max_align_t) inline unsigned char exception_area[256];
        inline std::size_t exception_top = 0;
        inline const void* handled = nullptr;
        inline const void* current = nullptr;
        template <typename T>
        T* allocate_exception() {
          std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
          if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
          exception_top = start + sizeof(T);
          return new (&exception_area[start]) T{};
        }
        struct Handling {
          const void* outer = handled;
          const void* outer_current = current;
          explicit Handling(const void* exception) { handled = current = exception; }
          ~Handling() { handled = outer; current = outer_current; }
        };
        struct Rescued {
          const void* outer = current;
          Rescued() { current = nullptr; }
          ~Rescued() { current = outer; }
        };
        }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp") }
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("nilable.hpp")).to eq(nilable_text) }
      it { expect(files.fetch("exception.hpp")).to eq(exception_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with locals that hold integer, Float and Bool literals" do
      let(:source) { <<~RUBY }
        a = 1
        b = 2.5
        c = true
        d = false
        e = a
        f = 3_000_000_000
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            int32_t a_2{};
            float b_3{};
            bool c_4{};
            bool d_5{};
            int32_t e_6{};
            int64_t f_7{};
            a_2 = 1;
            b_3 = 2.5f;
            c_4 = true;
            d_5 = false;
            e_6 = a_2;
            f_7 = 3000000000;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with locals that hold nil and values" do
      let(:source) { <<~RUBY }
        e = nil
        f = nil
        f = 3
        g = f
        f = e
        h = nil
        h = 1.5
        i = h
        m = nil
        m = false
        n = m
        m = true
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            ::BareRuby::Nilable<int32_t> f_2{};
            int32_t g_3{};
            ::BareRuby::Nilable<float> h_4{};
            float i_5{};
            uint8_t m_6{2};
            bool n_7{};
            f_2 = ::BareRuby::Nilable<int32_t>{};
            f_2 = ::BareRuby::Nilable<int32_t>{true, 3};
            g_3 = f_2.value;
            f_2 = ::BareRuby::Nilable<int32_t>{};
            h_4 = ::BareRuby::Nilable<float>{};
            h_4 = ::BareRuby::Nilable<float>{true, 1.5f};
            i_5 = h_4.value;
            m_6 = 2;
            m_6 = static_cast<uint8_t>(false);
            n_7 = (m_6 == 1);
            m_6 = static_cast<uint8_t>(true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments that use the value of another assignment" do
      let(:source) { <<~RUBY }
        a = 1
        h = (a = 4)
        f = nil
        g = (f = 5)
        k = (f = nil)
        f = (a = 6)
        m = 1
        m = (f = nil)
        b = nil
        c = (b = true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            int32_t a_2{};
            int32_t h_3{};
            ::BareRuby::Nilable<int32_t> f_4{};
            int32_t g_5{};
            ::BareRuby::Nilable<int32_t> m_6{};
            uint8_t b_7{2};
            bool c_8{};
            a_2 = 1;
            h_3 = (a_2 = 4);
            f_4 = ::BareRuby::Nilable<int32_t>{};
            g_5 = (f_4 = ::BareRuby::Nilable<int32_t>{true, 5}).value;
            f_4 = ::BareRuby::Nilable<int32_t>{};
            f_4 = ::BareRuby::Nilable<int32_t>{true, (a_2 = 6)};
            m_6 = ::BareRuby::Nilable<int32_t>{true, 1};
            m_6 = ((f_4 = ::BareRuby::Nilable<int32_t>{}), ::BareRuby::Nilable<int32_t>{});
            b_7 = 2;
            c_8 = ((b_7 = static_cast<uint8_t>(true)) == 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with the definitions of BasicObject and Object" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods that take positional arguments and return the value of the last statement" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pick(a, b) = b
        def me = self
        def none
        end
        def keep(a)
          b = a
          b
        end
        x = pick(1, 2.5)
        y = me
        none
        z = keep(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float pick_1(::BareRuby::aot::Object*, int32_t, float);
        ::BareRuby::aot::Object* me_2(::BareRuby::aot::Object*);
        void none_3(::BareRuby::aot::Object*);
        bool keep_4(::BareRuby::aot::Object*, bool);
        float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7) {
          return b_7;
        }
        ::BareRuby::aot::Object* me_2(::BareRuby::aot::Object* self_8) {
          return self_8;
        }
        void none_3(::BareRuby::aot::Object* self_9) {
        }
        bool keep_4(::BareRuby::aot::Object* self_10, bool a_11) {
          bool b_12{};
          b_12 = a_11;
          return b_12;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            float x_14{};
            ::BareRuby::aot::Object* y_15{};
            bool z_16{};
            x_14 = ::BareRuby::aot::pick_1(self_13, 1, 2.5f);
            y_15 = ::BareRuby::aot::me_2(self_13);
            ::BareRuby::aot::none_3(self_13);
            z_16 = ::BareRuby::aot::keep_4(self_13, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a method that two type tuples specialize and that calls a method defined after it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def outer(a) = inner(a)
        def inner(x) = x
        p = outer(1)
        q = outer(2.5)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t outer_1(::BareRuby::aot::Object*, int32_t);
        float outer_2(::BareRuby::aot::Object*, float);
        int32_t inner_3(::BareRuby::aot::Object*, int32_t);
        float inner_4(::BareRuby::aot::Object*, float);
        int32_t outer_1(::BareRuby::aot::Object* self_5, int32_t a_6) {
          return ::BareRuby::aot::inner_3(self_5, a_6);
        }
        float outer_2(::BareRuby::aot::Object* self_7, float a_8) {
          return ::BareRuby::aot::inner_4(self_7, a_8);
        }
        int32_t inner_3(::BareRuby::aot::Object* self_9, int32_t x_10) {
          return x_10;
        }
        float inner_4(::BareRuby::aot::Object* self_11, float x_12) {
          return x_12;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            int32_t p_14{};
            float q_15{};
            p_14 = ::BareRuby::aot::outer_1(self_13, 1);
            q_15 = ::BareRuby::aot::outer_2(self_13, 2.5f);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods that return with and without a value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def ret(a)
          return a
        end
        def ret0
          return
        end
        s = ret(1.5)
        t = ret0
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float ret_1(::BareRuby::aot::Object*, float);
        void ret0_2(::BareRuby::aot::Object*);
        float ret_1(::BareRuby::aot::Object* self_3, float a_4) {
          return a_4;
        }
        void ret0_2(::BareRuby::aot::Object* self_5) {
          return;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_6{&main_object};
            float s_7{};
            s_7 = ::BareRuby::aot::ret_1(self_6, 1.5f);
            ::BareRuby::aot::ret0_2(self_6);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that write self as the receiver" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def me = self
        def call_me = self.me
        y = self.me
        z = call_me
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::aot::Object* me_1(::BareRuby::aot::Object*);
        ::BareRuby::aot::Object* call_me_2(::BareRuby::aot::Object*);
        ::BareRuby::aot::Object* me_1(::BareRuby::aot::Object* self_3) {
          return self_3;
        }
        ::BareRuby::aot::Object* call_me_2(::BareRuby::aot::Object* self_4) {
          return ::BareRuby::aot::me_1(self_4);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_5{&main_object};
            ::BareRuby::aot::Object* y_6{};
            ::BareRuby::aot::Object* z_7{};
            y_6 = ::BareRuby::aot::me_1(self_5);
            z_7 = ::BareRuby::aot::call_me_2(self_5);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls whose receiver and arguments are evaluated in the order they are written" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pick(a, b) = b
        def none
        end
        def take(n) = 1
        def both(a, b) = pick(a, b)
        a = 1
        x = pick(a, b = 2.5)
        y = pick(1, pick(2, 3.5))
        z = take(none)
        v = both(a, 2.5)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float pick_1(::BareRuby::aot::Object*, int32_t, float);
        void none_2(::BareRuby::aot::Object*);
        int32_t take_3(::BareRuby::aot::Object*);
        float both_4(::BareRuby::aot::Object*, int32_t, float);
        float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7) {
          return b_7;
        }
        void none_2(::BareRuby::aot::Object* self_8) {
        }
        int32_t take_3(::BareRuby::aot::Object* self_9) {
          return 1;
        }
        float both_4(::BareRuby::aot::Object* self_10, int32_t a_11, float b_12) {
          int32_t arg_13{};
          float arg_14{};
          return (arg_13 = a_11, arg_14 = b_12, ::BareRuby::aot::pick_1(self_10, arg_13, arg_14));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_15{&main_object};
            int32_t a_16{};
            float x_17{};
            float b_18{};
            float y_19{};
            int32_t z_20{};
            float v_21{};
            int32_t arg_22{};
            float arg_23{};
            a_16 = 1;
            x_17 = (arg_22 = a_16, arg_23 = (b_18 = 2.5f), ::BareRuby::aot::pick_1(self_15, arg_22, arg_23));
            y_19 = ::BareRuby::aot::pick_1(self_15, 1, ::BareRuby::aot::pick_1(self_15, 2, 3.5f));
            z_20 = (::BareRuby::aot::none_2(self_15), ::BareRuby::aot::take_3(self_15));
            v_21 = ::BareRuby::aot::both_4(self_15, a_16, 2.5f);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that pass keyword arguments in an order different from the parameters" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def id(n) = n
        def area(width, scale:, depth:, unit:) = depth
        area(2, depth: 3, scale: 1.5, unit: nil)
        area(id(4), unit: id(nil), depth: id(5), scale: id(2.5))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t id_1(::BareRuby::aot::Object*, int32_t);
        void id_2(::BareRuby::aot::Object*);
        float id_3(::BareRuby::aot::Object*, float);
        int32_t area_4(::BareRuby::aot::Object*, int32_t, float, int32_t);
        int32_t id_1(::BareRuby::aot::Object* self_5, int32_t n_6) {
          return n_6;
        }
        void id_2(::BareRuby::aot::Object* self_7) {
        }
        float id_3(::BareRuby::aot::Object* self_8, float n_9) {
          return n_9;
        }
        int32_t area_4(::BareRuby::aot::Object* self_10, int32_t width_11, float scale_12, int32_t depth_13) {
          return depth_13;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_14{&main_object};
            int32_t arg_15{};
            int32_t arg_16{};
            float arg_17{};
            ::BareRuby::aot::area_4(self_14, 2, 1.5f, 3);
            (arg_15 = ::BareRuby::aot::id_1(self_14, 4), ::BareRuby::aot::id_2(self_14), arg_16 = ::BareRuby::aot::id_1(self_14, 5), arg_17 = ::BareRuby::aot::id_3(self_14, 2.5f), ::BareRuby::aot::area_4(self_14, arg_15, arg_17, arg_16));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that leave out positional and keyword parameters that have default values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def id(n) = n
        def area(width, height = id(width), scale:, depth: height) = depth
        def middle(a, b = 5, c) = b
        def last(n = nil, m = id(n)) = n
        area(2, scale: 1.5)
        area(2, 3, depth: 4, scale: 1.5)
        middle(6, 7)
        last
        last(nil, 8)
        last(9)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t id_1(::BareRuby::aot::Object*, int32_t);
        void id_2(::BareRuby::aot::Object*);
        int32_t area_3(::BareRuby::aot::Object*, int32_t, float);
        int32_t area_4(::BareRuby::aot::Object*, int32_t, int32_t, float, int32_t);
        int32_t middle_5(::BareRuby::aot::Object*, int32_t, int32_t);
        void last_6(::BareRuby::aot::Object*);
        void last_7(::BareRuby::aot::Object*, int32_t);
        int32_t last_8(::BareRuby::aot::Object*, int32_t);
        int32_t id_1(::BareRuby::aot::Object* self_9, int32_t n_10) {
          return n_10;
        }
        void id_2(::BareRuby::aot::Object* self_11) {
        }
        int32_t area_3(::BareRuby::aot::Object* self_12, int32_t width_13, float scale_14) {
          int32_t height_15{};
          int32_t depth_16{};
          height_15 = ::BareRuby::aot::id_1(self_12, width_13);
          depth_16 = height_15;
          return depth_16;
        }
        int32_t area_4(::BareRuby::aot::Object* self_17, int32_t width_18, int32_t height_19, float scale_20, int32_t depth_21) {
          return depth_21;
        }
        int32_t middle_5(::BareRuby::aot::Object* self_22, int32_t a_23, int32_t c_24) {
          int32_t b_25{};
          b_25 = 5;
          return b_25;
        }
        void last_6(::BareRuby::aot::Object* self_26) {
          ::BareRuby::aot::id_2(self_26);
        }
        void last_7(::BareRuby::aot::Object* self_27, int32_t m_28) {
        }
        int32_t last_8(::BareRuby::aot::Object* self_29, int32_t n_30) {
          int32_t m_31{};
          m_31 = ::BareRuby::aot::id_1(self_29, n_30);
          return n_30;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_32{&main_object};
            ::BareRuby::aot::area_3(self_32, 2, 1.5f);
            ::BareRuby::aot::area_4(self_32, 2, 3, 1.5f, 4);
            ::BareRuby::aot::middle_5(self_32, 6, 7);
            ::BareRuby::aot::last_6(self_32);
            ::BareRuby::aot::last_7(self_32, 8);
            ::BareRuby::aot::last_8(self_32, 9);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a default value that passes a block to a method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def value = yield
        def d(x = value { 1 }) = x
        d
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t d_1(::BareRuby::aot::Object*);
        int32_t d_1(::BareRuby::aot::Object* self_2) {
          int32_t x_3{};
          ::BareRuby::aot::Object* self_4{};
          {
            self_4 = self_2;
            {
              x_3 = 1;
            }
          }
          return x_3;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_5{&main_object};
            ::BareRuby::aot::d_1(self_5);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a default value that calls a method of the receiver before a yield" do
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
        class Counter
          def count = 7
          def each_from(a = count) = yield(a)
        end
        Counter.new.each_from { |v| show(v) }
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n") }
    end

    context "with default values that return from the method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def id(n) = n
        def early(c, n = (return 7 if c; 3)) = n
        def nested(c, n: id(c ? (return 8) : 4)) = n
        early(true)
        early(true, 1)
        nested(false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t id_1(::BareRuby::aot::Object*, int32_t);
        int32_t early_2(::BareRuby::aot::Object*, bool);
        int32_t early_3(::BareRuby::aot::Object*, bool, int32_t);
        int32_t nested_4(::BareRuby::aot::Object*, bool);
        int32_t id_1(::BareRuby::aot::Object* self_5, int32_t n_6) {
          return n_6;
        }
        int32_t early_2(::BareRuby::aot::Object* self_7, bool c_8) {
          int32_t n_9{};
          if (c_8) {
            return 7;
          }
          n_9 = 3;
          return n_9;
        }
        int32_t early_3(::BareRuby::aot::Object* self_10, bool c_11, int32_t n_12) {
          return n_12;
        }
        int32_t nested_4(::BareRuby::aot::Object* self_13, bool c_14) {
          int32_t n_15{};
          int32_t arg_16{};
          if (c_14) {
            return 8;
          } else {
            arg_16 = 4;
          }
          n_15 = ::BareRuby::aot::id_1(self_13, arg_16);
          return n_15;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_17{&main_object};
            ::BareRuby::aot::early_2(self_17, true);
            ::BareRuby::aot::early_3(self_17, true, 1);
            ::BareRuby::aot::nested_4(self_17, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with default values that read parameters before their values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def pick(a, x = 7, y = 8) = y
          def unused(x) = x
        end
        class Integer
          def pick(a, x = super, y = 5) = x
          def unused(x = super(x)) = 6
        end
        def own(x = x) = x
        def keyword(k: k) = k
        def before(x = (y = x; 3)) = y
        def after(x = (y = x; 3)) = x
        def chosen(x = (x || 4)) = x
        show(own)
        show(own(1))
        show(keyword)
        show(before)
        show(before(2))
        show(after)
        show(chosen)
        show(5.pick(1))
        show(5.unused)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      let(:expected_text) { "nil\n1\nnil\nnil\nnil\n3\n4\nnil\n6\n" }

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
    end

    context "with supers in default values that pass keyword parameters whose default values are literals" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_float, returns: nil, parameters: { value: Float }
          Primitive.native_def :show, function: :show_bool, returns: nil, parameters: { value: Bool }
          Primitive.native_def :show, function: :show_symbol, returns: nil, parameters: { value: Symbol }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def count(a, x = 7, n: 0, m: 0) = n
          def rate(a, x = 7, n: 0.5) = n
          def on(a, x = 7, n: false) = n
          def off(a, x = 7, n: true) = n
          def word(a, x = 7, n: :b) = n
          def none(a, x = 7, n: 1) = n
          def after(j: 0, n: 0) = n
          def early(a, x = 7, n: 0) = n
        end
        class Integer
          def count(a, x = super, n: 3, m: 4) = x
          def rate(a, x = super, n: 1.5) = x
          def on(a, x = super, n: true) = x
          def off(a, x = super, n: false) = x
          def word(a, x = super, n: :a) = x
          def none(a, x = super, n: nil) = x
          def after(j: super, n: 8) = j
          def early(a, x = (while true; return super; end), n: 6) = x
        end
        show(5.count(1))
        show(5.count(1, n: 9))
        show(5.count(1, m: 9))
        show(5.rate(1))
        show(5.on(1))
        show(5.off(1))
        show(5.word(1))
        show(5.none(1))
        show(5.after)
        show(5.early(1))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_float(float value) { std::printf("%.1f\\n", value); }
        void BareRuby::Object::show_bool(bool value) { std::puts(value ? "true" : "false"); }
        void BareRuby::Object::show_symbol(uint32_t value) { std::printf("%s\\n", BareRuby::symbol_names[value].bytes); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      let(:expected_text) { "3\n9\n3\n1.5\ntrue\nfalse\na\nnil\n8\n6\n" }

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
    end

    context "with supers in default values that pass parameters whose default values are not assigned first" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
          def optional(x = 7, y = 8) = y
          def constant(x = 7, n: 8) = n
          def text(x = 7, n: 8) = n
        end
        ONE = 1
        class Integer
          def optional(x = super, y = 1) = x
          def constant(x = super, n: ONE) = x
          def text(x = super, n: "a") = x
        end
        show(5.optional)
        show(5.constant)
        show(5.text)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("nil\nnil\nnil\n") }
    end

    context "with a block that reads its parameter in the default value before the value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        end
        def both
          yield
          yield(1)
        end
        both do |x = (y = x; z = 2; 3)|
          show(x)
          show(y)
          show(z)
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\nnil\n2\n1\nnil\nnil\n") }
    end

    context "with calls in a loop that assign parameters in a branch before their default values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
          Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
        end
        def m(c, x = (x = 1 if c; y = x; 5)) = yield(y)
        def go(c) = yield(1, c)
        first = true
        again = true
        while again
          again = first
          m(first) { |value| show(value) }
          go(first) { |a, c, x = (x = a if c; y = x; 5)| show(y) }
          first = false
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::printf("nil\\n"); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n1\nnil\nnil\n") }
    end

    context "with methods that forward positional and keyword arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def area(width, height = 6, scale: 1.5) = height
        def forward(width, ...) = area(width, ...)
        def all(...) = area(...)
        forward(1, 2, scale: 2.5)
        all(3)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t area_1(::BareRuby::aot::Object*, int32_t, int32_t, float);
        int32_t area_2(::BareRuby::aot::Object*, int32_t);
        int32_t forward_3(::BareRuby::aot::Object*, int32_t, int32_t, float);
        int32_t all_4(::BareRuby::aot::Object*, int32_t);
        int32_t area_1(::BareRuby::aot::Object* self_5, int32_t width_6, int32_t height_7, float scale_8) {
          return height_7;
        }
        int32_t area_2(::BareRuby::aot::Object* self_9, int32_t width_10) {
          int32_t height_11{};
          float scale_12{};
          scale_12 = 1.5f;
          height_11 = 6;
          return height_11;
        }
        int32_t forward_3(::BareRuby::aot::Object* self_13, int32_t width_14, int32_t forwarded_15, float scale_16) {
          int32_t arg_17{};
          int32_t arg_18{};
          float arg_19{};
          return (arg_17 = width_14, arg_18 = forwarded_15, arg_19 = scale_16, ::BareRuby::aot::area_1(self_13, arg_17, arg_18, arg_19));
        }
        int32_t all_4(::BareRuby::aot::Object* self_20, int32_t forwarded_21) {
          return ::BareRuby::aot::area_2(self_20, forwarded_21);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::aot::forward_3(self_22, 1, 2, 2.5f);
            ::BareRuby::aot::all_4(self_22, 3);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in a keyword argument between other keyword arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def area(width:, height:, scale:) = height
        def first(c, a) = area(scale: a, height: c ? (return 1.5) : 2.5, width: a)
        first(true, 1)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float area_1(::BareRuby::aot::Object*, int32_t, float, int32_t);
        float first_2(::BareRuby::aot::Object*, bool, int32_t);
        float area_1(::BareRuby::aot::Object* self_3, int32_t width_4, float height_5, int32_t scale_6) {
          return height_5;
        }
        float first_2(::BareRuby::aot::Object* self_7, bool c_8, int32_t a_9) {
          int32_t arg_10{};
          float arg_11{};
          arg_10 = a_9;
          if (c_8) {
            return 1.5f;
          } else {
            arg_11 = 2.5f;
          }
          return ::BareRuby::aot::area_1(self_7, a_9, arg_11, arg_10);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            ::BareRuby::aot::first_2(self_12, true, 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that pass the same keyword twice" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def id(n) = n
        def label(key:) = key
        def back(c) = label(key: 1, key: c ? (return 2) : 3)
        label(key: id(4), key: id(5))
        label(key: id(6), key: 7)
        label(key: 8, key: id(9))
        back(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t id_1(::BareRuby::aot::Object*, int32_t);
        int32_t label_2(::BareRuby::aot::Object*, int32_t);
        int32_t back_3(::BareRuby::aot::Object*, bool);
        int32_t id_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
          return n_5;
        }
        int32_t label_2(::BareRuby::aot::Object* self_6, int32_t key_7) {
          return key_7;
        }
        int32_t back_3(::BareRuby::aot::Object* self_8, bool c_9) {
          int32_t arg_10{};
          if (c_9) {
            return 2;
          } else {
            arg_10 = 3;
          }
          return ::BareRuby::aot::label_2(self_8, arg_10);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            int32_t arg_12{};
            (::BareRuby::aot::id_1(self_11, 4), arg_12 = ::BareRuby::aot::id_1(self_11, 5), ::BareRuby::aot::label_2(self_11, arg_12));
            (::BareRuby::aot::id_1(self_11, 6), ::BareRuby::aot::label_2(self_11, 7));
            ::BareRuby::aot::label_2(self_11, ::BareRuby::aot::id_1(self_11, 9));
            ::BareRuby::aot::back_3(self_11, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose values are discarded, with an elsif and a return in a branch" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def check(c)
          return 1 if c
          if c then 2 elsif c then 3 else 4 end
          5
        end
        t = true
        x = check(t)
        if t then x = 6 end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t check_1(::BareRuby::aot::Object*, bool);
        int32_t check_1(::BareRuby::aot::Object* self_2, bool c_3) {
          if (c_3) {
            return 1;
          }
          if (c_3) {
            2;
          } else if (c_3) {
            3;
          } else {
            4;
          }
          return 5;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            bool t_5{};
            int32_t x_6{};
            t_5 = true;
            x_6 = ::BareRuby::aot::check_1(self_4, t_5);
            if (t_5) {
              x_6 = 6;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose values a local variable, a return and the last statement of a method take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pick(c) = c ? 1 : nil
        def grade(c)
          x = if c then return 1 else 2 end
          return (c ? x : 3)
        end
        t = true
        a = if t then 1 end
        b = if t then 2.5 else 3.5 end
        n = pick(t)
        g = grade(t)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> pick_1(::BareRuby::aot::Object*, bool);
        int32_t grade_2(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> pick_1(::BareRuby::aot::Object* self_3, bool c_4) {
          if (c_4) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t grade_2(::BareRuby::aot::Object* self_5, bool c_6) {
          int32_t x_7{};
          if (c_6) {
            return 1;
          } else {
            x_7 = 2;
          }
          if (c_6) {
            return x_7;
          } else {
            return 3;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            bool t_9{};
            ::BareRuby::Nilable<int32_t> a_10{};
            float b_11{};
            ::BareRuby::Nilable<int32_t> n_12{};
            int32_t g_13{};
            t_9 = true;
            if (t_9) {
              a_10 = ::BareRuby::Nilable<int32_t>{true, 1};
            } else {
              a_10 = ::BareRuby::Nilable<int32_t>{};
            }
            if (t_9) {
              b_11 = 2.5f;
            } else {
              b_11 = 3.5f;
            }
            n_12 = ::BareRuby::aot::pick_1(self_8, t_9);
            g_13 = ::BareRuby::aot::grade_2(self_8, t_9);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose conditions are Bool?, an integer that may be nil, nil, integers and two statements" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def maybe(c) = c ? 1 : nil
        def tri(c) = c ? true : nil
        def none = nil
        def one = 1
        t = true
        x = 0
        m = maybe(t)
        z = nil
        if tri(t) then x = 1 end
        if m then x = 2 end
        if z then x = 3 end
        if none then x = 4 end
        if 1 then x = 5 end
        if one then x = 6 end
        if (one; tri(t)) then x = 7 end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        uint8_t tri_2(::BareRuby::aot::Object*, bool);
        void none_3(::BareRuby::aot::Object*);
        int32_t one_4(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_5, bool c_6) {
          if (c_6) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        uint8_t tri_2(::BareRuby::aot::Object* self_7, bool c_8) {
          if (c_8) {
            return static_cast<uint8_t>(true);
          } else {
            return 2;
          }
        }
        void none_3(::BareRuby::aot::Object* self_9) {
        }
        int32_t one_4(::BareRuby::aot::Object* self_10) {
          return 1;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            bool t_12{};
            int32_t x_13{};
            ::BareRuby::Nilable<int32_t> m_14{};
            t_12 = true;
            x_13 = 0;
            m_14 = ::BareRuby::aot::maybe_1(self_11, t_12);
            if ((::BareRuby::aot::tri_2(self_11, t_12)) == 1) {
              x_13 = 1;
            }
            if (m_14.present) {
              x_13 = 2;
            }
            ::BareRuby::aot::none_3(self_11);
            x_13 = 5;
            ::BareRuby::aot::one_4(self_11);
            x_13 = 6;
            if ((::BareRuby::aot::one_4(self_11), (::BareRuby::aot::tri_2(self_11, t_12)) == 1)) {
              x_13 = 7;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs whose values an argument and the value of an assignment take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def check(c) = c ? 1 : 2
        def none = nil
        def drop(v) = nil
        t = true
        a = take(t ? check(t) : nil)
        b = (c = if t then 1 end)
        d = take(if t then none; 2 end)
        drop(t ? none : nil)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
        int32_t check_2(::BareRuby::aot::Object*, bool);
        void none_3(::BareRuby::aot::Object*);
        void drop_4(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object* self_5, ::BareRuby::Nilable<int32_t> n_6) {
          return n_6;
        }
        int32_t check_2(::BareRuby::aot::Object* self_7, bool c_8) {
          if (c_8) {
            return 1;
          } else {
            return 2;
          }
        }
        void none_3(::BareRuby::aot::Object* self_9) {
        }
        void drop_4(::BareRuby::aot::Object* self_10) {
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            bool t_12{};
            ::BareRuby::Nilable<int32_t> a_13{};
            ::BareRuby::Nilable<int32_t> b_14{};
            ::BareRuby::Nilable<int32_t> c_15{};
            ::BareRuby::Nilable<int32_t> d_16{};
            t_12 = true;
            a_13 = ::BareRuby::aot::take_1(self_11, (t_12 ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::check_2(self_11, t_12)} : ::BareRuby::Nilable<int32_t>{}));
            b_14 = (c_15 = (t_12 ? ::BareRuby::Nilable<int32_t>{true, 1} : ::BareRuby::Nilable<int32_t>{}));
            d_16 = ::BareRuby::aot::take_1(self_11, (t_12 ? (::BareRuby::aot::none_3(self_11), ::BareRuby::Nilable<int32_t>{true, 2}) : ::BareRuby::Nilable<int32_t>{}));
            ((t_12 ? static_cast<void>(::BareRuby::aot::none_3(self_11)) : static_cast<void>(0)), ::BareRuby::aot::drop_4(self_11));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with cases without a value whose values are discarded, assigned and passed" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag = true
        def take(n) = n
        t = true
        w = case
            when t, flag then 1
            when flag then nil
            end
        case
        when t then w = 2
        else w = 3
        end
        v = take(case when t then 4 when flag then 5 end)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> take_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
        bool flag_1(::BareRuby::aot::Object* self_3) {
          return true;
        }
        ::BareRuby::Nilable<int32_t> take_2(::BareRuby::aot::Object* self_4, ::BareRuby::Nilable<int32_t> n_5) {
          return n_5;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_6{&main_object};
            bool t_7{};
            ::BareRuby::Nilable<int32_t> w_8{};
            ::BareRuby::Nilable<int32_t> v_9{};
            t_7 = true;
            if (t_7 || ::BareRuby::aot::flag_1(self_6)) {
              w_8 = ::BareRuby::Nilable<int32_t>{true, 1};
            } else if (::BareRuby::aot::flag_1(self_6)) {
              w_8 = ::BareRuby::Nilable<int32_t>{};
            } else {
              w_8 = ::BareRuby::Nilable<int32_t>{};
            }
            if (t_7) {
              w_8 = ::BareRuby::Nilable<int32_t>{true, 2};
            } else {
              w_8 = ::BareRuby::Nilable<int32_t>{true, 3};
            }
            v_9 = ::BareRuby::aot::take_2(self_6, (t_7 ? ::BareRuby::Nilable<int32_t>{true, 4} : (::BareRuby::aot::flag_1(self_6) ? ::BareRuby::Nilable<int32_t>{true, 5} : ::BareRuby::Nilable<int32_t>{})));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with && and || whose values are discarded, assigned and passed and logical assignments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def maybe(c) = c ? 1 : nil
        def tri(c) = c ? true : nil
        def take(n) = n
        t = true
        y = maybe(t) || 5
        z = maybe(t) && 2.5
        b = tri(t) && t
        t && (b = nil)
        t || (b = nil)
        v = maybe(t)
        v ||= 3
        a = take(maybe(t) || 8)
        u = take(v || 9)
        e = take(nil || 4)
        w = 1 && 2.5
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        uint8_t tri_2(::BareRuby::aot::Object*, bool);
        int32_t take_3(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_4, bool c_5) {
          if (c_5) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        uint8_t tri_2(::BareRuby::aot::Object* self_6, bool c_7) {
          if (c_7) {
            return static_cast<uint8_t>(true);
          } else {
            return 2;
          }
        }
        int32_t take_3(::BareRuby::aot::Object* self_8, int32_t n_9) {
          return n_9;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            bool t_11{};
            int32_t y_12{};
            ::BareRuby::Nilable<float> z_13{};
            uint8_t b_14{2};
            ::BareRuby::Nilable<int32_t> v_15{};
            int32_t a_16{};
            int32_t u_17{};
            int32_t e_18{};
            float w_19{};
            ::BareRuby::Nilable<int32_t> left_20{};
            uint8_t left_21{};
            ::BareRuby::Nilable<int32_t> left_22{};
            t_11 = true;
            if ((left_20 = ::BareRuby::aot::maybe_1(self_10, t_11)).present) {
              y_12 = left_20.value;
            } else {
              y_12 = 5;
            }
            if ((::BareRuby::aot::maybe_1(self_10, t_11)).present) {
              z_13 = ::BareRuby::Nilable<float>{true, 2.5f};
            } else {
              z_13 = ::BareRuby::Nilable<float>{};
            }
            if ((left_21 = ::BareRuby::aot::tri_2(self_10, t_11)) == 1) {
              b_14 = static_cast<uint8_t>(t_11);
            } else {
              b_14 = left_21;
            }
            if (t_11) {
              b_14 = 2;
            }
            if (!(t_11)) {
              b_14 = 2;
            }
            v_15 = ::BareRuby::aot::maybe_1(self_10, t_11);
            if (!(v_15.present)) {
              v_15 = ::BareRuby::Nilable<int32_t>{true, 3};
            }
            a_16 = ::BareRuby::aot::take_3(self_10, ((left_22 = ::BareRuby::aot::maybe_1(self_10, t_11)).present ? left_22.value : 8));
            u_17 = ::BareRuby::aot::take_3(self_10, (v_15.present ? v_15.value : 9));
            e_18 = ::BareRuby::aot::take_3(self_10, 4);
            1;
            w_19 = 2.5f;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that merge a 32-bit integer that may be nil with a 64-bit integer" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def maybe(c) = c ? 1 : nil
        def take(n) = n
        t = true
        l = t ? maybe(t) : 3_000_000_000
        k = take(t ? maybe(t) : 3_000_000_000)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int64_t> take_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int64_t>);
        ::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_3, bool c_4) {
          if (c_4) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int64_t> take_2(::BareRuby::aot::Object* self_5, ::BareRuby::Nilable<int64_t> n_6) {
          return n_6;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_7{&main_object};
            bool t_8{};
            ::BareRuby::Nilable<int64_t> l_9{};
            ::BareRuby::Nilable<int64_t> k_10{};
            t_8 = true;
            if (t_8) {
              l_9 = static_cast<::BareRuby::Nilable<int64_t>>(::BareRuby::aot::maybe_1(self_7, t_8));
            } else {
              l_9 = ::BareRuby::Nilable<int64_t>{true, 3000000000};
            }
            k_10 = ::BareRuby::aot::take_2(self_7, (t_8 ? static_cast<::BareRuby::Nilable<int64_t>>(::BareRuby::aot::maybe_1(self_7, t_8)) : ::BareRuby::Nilable<int64_t>{true, 3000000000}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in an argument after and before other arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pick(a, b, d) = b
        def take(n) = n
        def first(c, a) = pick(a, c ? (return 1.5) : 2.5, a)
        def only(c) = take(c ? (return 1) : 2)
        first(true, 1)
        only(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float pick_1(::BareRuby::aot::Object*, int32_t, float, int32_t);
        int32_t take_2(::BareRuby::aot::Object*, int32_t);
        float first_3(::BareRuby::aot::Object*, bool, int32_t);
        int32_t only_4(::BareRuby::aot::Object*, bool);
        float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7, int32_t d_8) {
          return b_7;
        }
        int32_t take_2(::BareRuby::aot::Object* self_9, int32_t n_10) {
          return n_10;
        }
        float first_3(::BareRuby::aot::Object* self_11, bool c_12, int32_t a_13) {
          int32_t arg_14{};
          float arg_15{};
          arg_14 = a_13;
          if (c_12) {
            return 1.5f;
          } else {
            arg_15 = 2.5f;
          }
          return ::BareRuby::aot::pick_1(self_11, arg_14, arg_15, a_13);
        }
        int32_t only_4(::BareRuby::aot::Object* self_16, bool c_17) {
          int32_t arg_18{};
          if (c_17) {
            return 1;
          } else {
            arg_18 = 2;
          }
          return ::BareRuby::aot::take_2(self_16, arg_18);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_19{&main_object};
            ::BareRuby::aot::first_3(self_19, true, 1);
            ::BareRuby::aot::only_4(self_19, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a case, an && and an || that return in an argument and an if that returns in an argument of nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def flag(b) = b
        def drop(v) = nil
        def pick(c) = take(case when c then return 1 else 2 end)
        def deny(c) = flag(c && (return false))
        def allow(c, d) = flag(c || (return d))
        def skip(c) = drop(c ? (return) : nil)
        pick(true)
        deny(true)
        allow(true, false)
        skip(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t take_1(::BareRuby::aot::Object*, int32_t);
        bool flag_2(::BareRuby::aot::Object*, bool);
        void drop_3(::BareRuby::aot::Object*);
        int32_t pick_4(::BareRuby::aot::Object*, bool);
        bool deny_5(::BareRuby::aot::Object*, bool);
        bool allow_6(::BareRuby::aot::Object*, bool, bool);
        void skip_7(::BareRuby::aot::Object*, bool);
        int32_t take_1(::BareRuby::aot::Object* self_8, int32_t n_9) {
          return n_9;
        }
        bool flag_2(::BareRuby::aot::Object* self_10, bool b_11) {
          return b_11;
        }
        void drop_3(::BareRuby::aot::Object* self_12) {
        }
        int32_t pick_4(::BareRuby::aot::Object* self_13, bool c_14) {
          int32_t arg_15{};
          if (c_14) {
            return 1;
          } else {
            arg_15 = 2;
          }
          return ::BareRuby::aot::take_1(self_13, arg_15);
        }
        bool deny_5(::BareRuby::aot::Object* self_16, bool c_17) {
          bool arg_18{};
          if (c_17) {
            return false;
          } else {
            arg_18 = false;
          }
          return ::BareRuby::aot::flag_2(self_16, arg_18);
        }
        bool allow_6(::BareRuby::aot::Object* self_19, bool c_20, bool d_21) {
          bool arg_22{};
          if (c_20) {
            arg_22 = true;
          } else {
            return d_21;
          }
          return ::BareRuby::aot::flag_2(self_19, arg_22);
        }
        void skip_7(::BareRuby::aot::Object* self_23, bool c_24) {
          if (c_24) {
            return;
          } else {
          }
          ::BareRuby::aot::drop_3(self_23);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::aot::pick_4(self_25, true);
            ::BareRuby::aot::deny_5(self_25, true);
            ::BareRuby::aot::allow_6(self_25, true, false);
            ::BareRuby::aot::skip_7(self_25, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in a receiver" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def call_on(c, a) = (c ? (return 1) : self).take(a)
        call_on(true, 1)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t take_1(::BareRuby::aot::Object*, int32_t);
        int32_t call_on_2(::BareRuby::aot::Object*, bool, int32_t);
        int32_t take_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
          return n_4;
        }
        int32_t call_on_2(::BareRuby::aot::Object* self_5, bool c_6, int32_t a_7) {
          ::BareRuby::aot::Object* arg_8{};
          if (c_6) {
            return 1;
          } else {
            arg_8 = self_5;
          }
          return ::BareRuby::aot::take_1(arg_8, a_7);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_9{&main_object};
            ::BareRuby::aot::call_on_2(self_9, true, 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the value of an assignment inside an assignment and an argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def nest(c)
          y = nil
          x = (y = (c ? (return 4) : 5))
          x
        end
        def pass(c) = take(z = (c ? (return 6) : 7))
        nest(true)
        pass(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t take_1(::BareRuby::aot::Object*, int32_t);
        int32_t nest_2(::BareRuby::aot::Object*, bool);
        int32_t pass_3(::BareRuby::aot::Object*, bool);
        int32_t take_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
          return n_5;
        }
        int32_t nest_2(::BareRuby::aot::Object* self_6, bool c_7) {
          ::BareRuby::Nilable<int32_t> y_8{};
          int32_t x_9{};
          y_8 = ::BareRuby::Nilable<int32_t>{};
          if (c_7) {
            return 4;
          } else {
            y_8 = ::BareRuby::Nilable<int32_t>{true, 5};
          }
          x_9 = y_8.value;
          return x_9;
        }
        int32_t pass_3(::BareRuby::aot::Object* self_10, bool c_11) {
          int32_t z_12{};
          int32_t arg_13{};
          if (c_11) {
            return 6;
          } else {
            z_12 = 7;
          }
          arg_13 = z_12;
          return ::BareRuby::aot::take_1(self_10, arg_13);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_14{&main_object};
            ::BareRuby::aot::nest_2(self_14, true);
            ::BareRuby::aot::pass_3(self_14, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the condition of an if after a statement, of an elsif and of a second when" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def first(c, d)
          if (flag(d); c ? (return 1) : d)
            2
          else
            3
          end
        end
        def second(c, d)
          if d
            4
          elsif (c ? (return 5) : d)
            6
          else
            7
          end
        end
        def later(c, d)
          case
          when d, c ? (return 8) : d then 9
          else 10
          end
        end
        first(true, false)
        second(true, false)
        later(true, false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        int32_t first_2(::BareRuby::aot::Object*, bool, bool);
        int32_t second_3(::BareRuby::aot::Object*, bool, bool);
        int32_t later_4(::BareRuby::aot::Object*, bool, bool);
        bool flag_1(::BareRuby::aot::Object* self_5, bool b_6) {
          return b_6;
        }
        int32_t first_2(::BareRuby::aot::Object* self_7, bool c_8, bool d_9) {
          bool value_10{};
          ::BareRuby::aot::flag_1(self_7, d_9);
          if (c_8) {
            return 1;
          } else {
            value_10 = d_9;
          }
          if (value_10) {
            return 2;
          } else {
            return 3;
          }
        }
        int32_t second_3(::BareRuby::aot::Object* self_11, bool c_12, bool d_13) {
          bool value_14{};
          if (d_13) {
            return 4;
          } else {
            if (c_12) {
              return 5;
            } else {
              value_14 = d_13;
            }
            if (value_14) {
              return 6;
            } else {
              return 7;
            }
          }
        }
        int32_t later_4(::BareRuby::aot::Object* self_15, bool c_16, bool d_17) {
          bool match_18{};
          bool value_19{};
          match_18 = d_17;
          if (!match_18) {
            if (c_16) {
              return 8;
            } else {
              value_19 = d_17;
            }
            match_18 = value_19;
          }
          if (match_18) {
            return 9;
          } else {
            return 10;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            ::BareRuby::aot::first_2(self_20, true, false);
            ::BareRuby::aot::second_3(self_20, true, false);
            ::BareRuby::aot::later_4(self_20, true, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return on the left of an && and an || whose values are passed, assigned and discarded" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def both(c, d) = flag((c ? (return true) : d) && d)
        def either(c, d)
          x = (c ? (return false) : d) || d
          x
        end
        def drop(c, d)
          (c ? (return 1) : d) && flag(d)
          2
        end
        both(true, false)
        either(true, false)
        drop(true, false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        bool both_2(::BareRuby::aot::Object*, bool, bool);
        bool either_3(::BareRuby::aot::Object*, bool, bool);
        int32_t drop_4(::BareRuby::aot::Object*, bool, bool);
        bool flag_1(::BareRuby::aot::Object* self_5, bool b_6) {
          return b_6;
        }
        bool both_2(::BareRuby::aot::Object* self_7, bool c_8, bool d_9) {
          bool arg_10{};
          bool value_11{};
          if (c_8) {
            return true;
          } else {
            value_11 = d_9;
          }
          if (value_11) {
            arg_10 = d_9;
          } else {
            arg_10 = false;
          }
          return ::BareRuby::aot::flag_1(self_7, arg_10);
        }
        bool either_3(::BareRuby::aot::Object* self_12, bool c_13, bool d_14) {
          bool x_15{};
          bool value_16{};
          if (c_13) {
            return false;
          } else {
            value_16 = d_14;
          }
          if (value_16) {
            x_15 = true;
          } else {
            x_15 = d_14;
          }
          return x_15;
        }
        int32_t drop_4(::BareRuby::aot::Object* self_17, bool c_18, bool d_19) {
          bool value_20{};
          if (c_18) {
            return 1;
          } else {
            value_20 = d_19;
          }
          if (value_20) {
            ::BareRuby::aot::flag_1(self_17, d_19);
          }
          return 2;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_21{&main_object};
            ::BareRuby::aot::both_2(self_21, true, false);
            ::BareRuby::aot::either_3(self_21, true, false);
            ::BareRuby::aot::drop_4(self_21, true, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an if that returns in an argument of the value of a return" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def back(c)
          return take(c ? (return 3) : 4)
        end
        back(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t take_1(::BareRuby::aot::Object*, int32_t);
        int32_t back_2(::BareRuby::aot::Object*, bool);
        int32_t take_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
          return n_4;
        }
        int32_t back_2(::BareRuby::aot::Object* self_5, bool c_6) {
          int32_t arg_7{};
          if (c_6) {
            return 3;
          } else {
            arg_7 = 4;
          }
          return ::BareRuby::aot::take_1(self_5, arg_7);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            ::BareRuby::aot::back_2(self_8, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with while and until loops whose values are discarded, with a break and a next to the loop around each" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def outer(c, d)
          while c
            until d
              d = flag(c)
              next flag(d) if d
              break
            end
            c = d ? false : flag(c)
          end
          2
        end
        outer(true, false)
        flag(true) while (t = false; t)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        int32_t outer_2(::BareRuby::aot::Object*, bool, bool);
        bool flag_1(::BareRuby::aot::Object* self_3, bool b_4) {
          return b_4;
        }
        int32_t outer_2(::BareRuby::aot::Object* self_5, bool c_6, bool d_7) {
          while (c_6) {
            while (!(d_7)) {
              d_7 = ::BareRuby::aot::flag_1(self_5, c_6);
              if (d_7) {
                ::BareRuby::aot::flag_1(self_5, d_7);
                continue;
              }
              break;
            }
            if (d_7) {
              c_6 = false;
            } else {
              c_6 = ::BareRuby::aot::flag_1(self_5, c_6);
            }
          }
          return 2;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            bool t_9{};
            ::BareRuby::aot::outer_2(self_8, true, false);
            while ((t_9 = false, t_9)) {
              ::BareRuby::aot::flag_1(self_8, true);
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with loops whose values are written to a variable or returned, ended by a break or by the condition" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def assigned(c)
          x = while c
            y = x
            break 5 if flag(c)
            c = false
          end
          x
        end
        def returned(c)
          return (until c do break true end)
        end
        def last(c)
          until c
            c = flag(true)
            break 2.5 if c
            break
          end
        end
        def ended(c)
          x = while c do c = false end
          x
        end
        assigned(true)
        returned(false)
        last(false)
        ended(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> assigned_2(::BareRuby::aot::Object*, bool);
        uint8_t returned_3(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<float> last_4(::BareRuby::aot::Object*, bool);
        void ended_5(::BareRuby::aot::Object*, bool);
        bool flag_1(::BareRuby::aot::Object* self_6, bool b_7) {
          return b_7;
        }
        ::BareRuby::Nilable<int32_t> assigned_2(::BareRuby::aot::Object* self_8, bool c_9) {
          ::BareRuby::Nilable<int32_t> x_10{};
          while (true) {
            if (!(c_9)) {
              x_10 = ::BareRuby::Nilable<int32_t>{};
              break;
            }
            if (::BareRuby::aot::flag_1(self_8, c_9)) {
              x_10 = ::BareRuby::Nilable<int32_t>{true, 5};
              break;
            }
            c_9 = false;
          }
          return x_10;
        }
        uint8_t returned_3(::BareRuby::aot::Object* self_11, bool c_12) {
          while (true) {
            if (c_12) {
              return 2;
            }
            return static_cast<uint8_t>(true);
          }
        }
        ::BareRuby::Nilable<float> last_4(::BareRuby::aot::Object* self_13, bool c_14) {
          while (true) {
            if (c_14) {
              return ::BareRuby::Nilable<float>{};
            }
            c_14 = ::BareRuby::aot::flag_1(self_13, true);
            if (c_14) {
              return ::BareRuby::Nilable<float>{true, 2.5f};
            }
            return ::BareRuby::Nilable<float>{};
          }
        }
        void ended_5(::BareRuby::aot::Object* self_15, bool c_16) {
          while (c_16) {
            c_16 = false;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_17{&main_object};
            ::BareRuby::aot::assigned_2(self_17, true);
            ::BareRuby::aot::returned_3(self_17, false);
            ::BareRuby::aot::last_4(self_17, false);
            ::BareRuby::aot::ended_5(self_17, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with loops whose conditions leave the loop or go to its next run" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def left(c, d)
          while (c ? (break 8) : d)
            d = false
          end
        end
        def again(c, d)
          until (d = flag(c); c ? c : (c = true; next))
            d = false
          end
          d
        end
        left(true, false)
        again(false, true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> left_2(::BareRuby::aot::Object*, bool, bool);
        bool again_3(::BareRuby::aot::Object*, bool, bool);
        bool flag_1(::BareRuby::aot::Object* self_4, bool b_5) {
          return b_5;
        }
        ::BareRuby::Nilable<int32_t> left_2(::BareRuby::aot::Object* self_6, bool c_7, bool d_8) {
          bool value_9{};
          while (true) {
            if (c_7) {
              return ::BareRuby::Nilable<int32_t>{true, 8};
            } else {
              value_9 = d_8;
            }
            if (!(value_9)) {
              return ::BareRuby::Nilable<int32_t>{};
            }
            d_8 = false;
          }
        }
        bool again_3(::BareRuby::aot::Object* self_10, bool c_11, bool d_12) {
          bool value_13{};
          while (true) {
            d_12 = ::BareRuby::aot::flag_1(self_10, c_11);
            if (c_11) {
              value_13 = c_11;
            } else {
              c_11 = true;
              continue;
            }
            if (value_13) {
              break;
            }
            d_12 = false;
          }
          return d_12;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_14{&main_object};
            ::BareRuby::aot::left_2(self_14, true, false);
            ::BareRuby::aot::again_3(self_14, false, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with loops used as an argument, a condition, a left side of && and the value of a nested write" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def take(n) = n
        def pass(c) = take(while c do break 4 end)
        def test(c)
          if (while c do break true end) then 1 else 2 end
        end
        def both(c) = (while c do break 1 end) && 3
        def nested(c)
          x = y = until c do break 6 end
          take(x)
          y
        end
        def alone(c) = take(until c do c = true end)
        def skipped(c)
          (while c do c = false end) && take(1)
          c
        end
        def stopped(c)
          while true
            (break if c) && take(2)
            c = true
          end
          c
        end
        pass(true)
        test(true)
        both(true)
        nested(false)
        alone(false)
        skipped(true)
        stopped(false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
        void take_2(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> pass_3(::BareRuby::aot::Object*, bool);
        int32_t test_4(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> both_5(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> nested_6(::BareRuby::aot::Object*, bool);
        void alone_7(::BareRuby::aot::Object*, bool);
        bool skipped_8(::BareRuby::aot::Object*, bool);
        bool stopped_9(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object* self_10, ::BareRuby::Nilable<int32_t> n_11) {
          return n_11;
        }
        void take_2(::BareRuby::aot::Object* self_12) {
        }
        ::BareRuby::Nilable<int32_t> pass_3(::BareRuby::aot::Object* self_13, bool c_14) {
          ::BareRuby::Nilable<int32_t> arg_15{};
          while (true) {
            if (!(c_14)) {
              arg_15 = ::BareRuby::Nilable<int32_t>{};
              break;
            }
            arg_15 = ::BareRuby::Nilable<int32_t>{true, 4};
            break;
          }
          return ::BareRuby::aot::take_1(self_13, arg_15);
        }
        int32_t test_4(::BareRuby::aot::Object* self_16, bool c_17) {
          uint8_t value_18{};
          while (true) {
            if (!(c_17)) {
              value_18 = 2;
              break;
            }
            value_18 = static_cast<uint8_t>(true);
            break;
          }
          if (value_18 == 1) {
            return 1;
          } else {
            return 2;
          }
        }
        ::BareRuby::Nilable<int32_t> both_5(::BareRuby::aot::Object* self_19, bool c_20) {
          ::BareRuby::Nilable<int32_t> value_21{};
          while (true) {
            if (!(c_20)) {
              value_21 = ::BareRuby::Nilable<int32_t>{};
              break;
            }
            value_21 = ::BareRuby::Nilable<int32_t>{true, 1};
            break;
          }
          if (value_21.present) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int32_t> nested_6(::BareRuby::aot::Object* self_22, bool c_23) {
          ::BareRuby::Nilable<int32_t> x_24{};
          ::BareRuby::Nilable<int32_t> y_25{};
          while (true) {
            if (c_23) {
              y_25 = ::BareRuby::Nilable<int32_t>{};
              break;
            }
            y_25 = ::BareRuby::Nilable<int32_t>{true, 6};
            break;
          }
          x_24 = y_25;
          ::BareRuby::aot::take_1(self_22, x_24);
          return y_25;
        }
        void alone_7(::BareRuby::aot::Object* self_26, bool c_27) {
          while (!(c_27)) {
            c_27 = true;
          }
          ::BareRuby::aot::take_2(self_26);
        }
        bool skipped_8(::BareRuby::aot::Object* self_28, bool c_29) {
          while (c_29) {
            c_29 = false;
          }
          return c_29;
        }
        bool stopped_9(::BareRuby::aot::Object* self_30, bool c_31) {
          while (true) {
            if (c_31) {
              break;
            }
            c_31 = true;
          }
          return c_31;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_32{&main_object};
            ::BareRuby::aot::pass_3(self_32, true);
            ::BareRuby::aot::test_4(self_32, true);
            ::BareRuby::aot::both_5(self_32, true);
            ::BareRuby::aot::nested_6(self_32, false);
            ::BareRuby::aot::alone_7(self_32, false);
            ::BareRuby::aot::skipped_8(self_32, true);
            ::BareRuby::aot::stopped_9(self_32, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls whose blocks are expanded, used as statements, a written value and a returned value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def helper(n) = n
        def twice
          helper(3)
          yield 1
          yield 2
        end
        def last = yield
        def run(n)
          twice { |m| helper(m) }
          x = last { helper(n); 4 }
          return last { x }
        end
        def inner(c) = last { c }
        run(5)
        inner(true)
        twice { |m| helper(m) }
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t helper_1(::BareRuby::aot::Object*, int32_t);
        int32_t run_2(::BareRuby::aot::Object*, int32_t);
        bool inner_3(::BareRuby::aot::Object*, bool);
        int32_t helper_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
          return n_5;
        }
        int32_t run_2(::BareRuby::aot::Object* self_6, int32_t n_7) {
          int32_t x_8{};
          ::BareRuby::aot::Object* self_9{};
          int32_t m_10{};
          int32_t m_11{};
          ::BareRuby::aot::Object* self_12{};
          ::BareRuby::aot::Object* self_13{};
          {
            self_9 = self_6;
            ::BareRuby::aot::helper_1(self_9, 3);
            {
              m_10 = 1;
              ::BareRuby::aot::helper_1(self_6, m_10);
            }
            {
              m_11 = 2;
              ::BareRuby::aot::helper_1(self_6, m_11);
            }
          }
          {
            self_12 = self_6;
            {
              ::BareRuby::aot::helper_1(self_6, n_7);
              x_8 = 4;
            }
          }
          {
            self_13 = self_6;
            {
              return x_8;
            }
          }
        }
        bool inner_3(::BareRuby::aot::Object* self_14, bool c_15) {
          ::BareRuby::aot::Object* self_16{};
          {
            self_16 = self_14;
            {
              return c_15;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_17{&main_object};
            ::BareRuby::aot::Object* self_18{};
            int32_t m_19{};
            int32_t m_20{};
            ::BareRuby::aot::run_2(self_17, 5);
            ::BareRuby::aot::inner_3(self_17, true);
            {
              self_18 = self_17;
              ::BareRuby::aot::helper_1(self_18, 3);
              {
                m_19 = 1;
                ::BareRuby::aot::helper_1(self_17, m_19);
              }
              {
                m_20 = 2;
                ::BareRuby::aot::helper_1(self_17, m_20);
              }
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with blocks that break out of their calls or go to their next runs" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def last = yield
        def twice
          yield 1
          yield 2
        end
        def forever
          while true
            yield
          end
        end
        def skip(c)
          twice { |n| next flag(c) if c; flag(false) }
          x = last { next 3 if c; 4 }
          x
        end
        def stop(c)
          forever { flag(c) ? break : (c = true) }
          y = forever { break 7 if c; c = flag(true) }
          y
        end
        def direct(c)
          forever { break 1 if c; c = true }
        end
        def leave(c)
          forever { return 2 if c; c = true }
          3
        end
        def ended(c)
          last { next if c; flag(c); nil }
        end
        skip(true)
        stop(false)
        direct(false)
        leave(false)
        ended(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        int32_t skip_2(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> stop_3(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> direct_4(::BareRuby::aot::Object*, bool);
        int32_t leave_5(::BareRuby::aot::Object*, bool);
        void ended_6(::BareRuby::aot::Object*, bool);
        bool flag_1(::BareRuby::aot::Object* self_7, bool b_8) {
          return b_8;
        }
        int32_t skip_2(::BareRuby::aot::Object* self_9, bool c_10) {
          int32_t x_11{};
          ::BareRuby::aot::Object* self_12{};
          int32_t n_13{};
          int32_t n_14{};
          ::BareRuby::aot::Object* self_15{};
          {
            self_12 = self_9;
            {
              n_13 = 1;
              if (c_10) {
                ::BareRuby::aot::flag_1(self_9, c_10);
                goto end_1;
              }
              ::BareRuby::aot::flag_1(self_9, false);
            }
            end_1:;
            {
              n_14 = 2;
              if (c_10) {
                ::BareRuby::aot::flag_1(self_9, c_10);
                goto end_2;
              }
              ::BareRuby::aot::flag_1(self_9, false);
            }
            end_2:;
          }
          {
            self_15 = self_9;
            {
              if (c_10) {
                x_11 = 3;
                goto end_3;
              }
              x_11 = 4;
            }
            end_3:;
          }
          return x_11;
        }
        ::BareRuby::Nilable<int32_t> stop_3(::BareRuby::aot::Object* self_16, bool c_17) {
          ::BareRuby::Nilable<int32_t> y_18{};
          ::BareRuby::aot::Object* self_19{};
          ::BareRuby::aot::Object* self_20{};
          {
            self_19 = self_16;
            while (true) {
              {
                if (::BareRuby::aot::flag_1(self_16, c_17)) {
                  goto end_4;
                } else {
                  c_17 = true;
                }
              }
            }
          }
          end_4:;
          {
            self_20 = self_16;
            while (true) {
              if (!(true)) {
                y_18 = ::BareRuby::Nilable<int32_t>{};
                break;
              }
              {
                if (c_17) {
                  y_18 = ::BareRuby::Nilable<int32_t>{true, 7};
                  goto end_5;
                }
                c_17 = ::BareRuby::aot::flag_1(self_16, true);
              }
            }
          }
          end_5:;
          return y_18;
        }
        ::BareRuby::Nilable<int32_t> direct_4(::BareRuby::aot::Object* self_21, bool c_22) {
          ::BareRuby::aot::Object* self_23{};
          {
            self_23 = self_21;
            while (true) {
              if (!(true)) {
                return ::BareRuby::Nilable<int32_t>{};
              }
              {
                if (c_22) {
                  return ::BareRuby::Nilable<int32_t>{true, 1};
                }
                c_22 = true;
              }
            }
          }
        }
        int32_t leave_5(::BareRuby::aot::Object* self_24, bool c_25) {
          ::BareRuby::aot::Object* self_26{};
          {
            self_26 = self_24;
            while (true) {
              {
                if (c_25) {
                  return 2;
                }
                c_25 = true;
              }
            }
          }
          return 3;
        }
        void ended_6(::BareRuby::aot::Object* self_27, bool c_28) {
          ::BareRuby::aot::Object* self_29{};
          {
            self_29 = self_27;
            {
              if (c_28) {
                goto end_6;
              }
              ::BareRuby::aot::flag_1(self_27, c_28);
            }
            end_6:;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_30{&main_object};
            ::BareRuby::aot::skip_2(self_30, true);
            ::BareRuby::aot::stop_3(self_30, false);
            ::BareRuby::aot::direct_4(self_30, false);
            ::BareRuby::aot::leave_5(self_30, false);
            ::BareRuby::aot::ended_6(self_30, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with grouped statements and expanded calls used as arguments, conditions and a left side of &&" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def flag(b) = b
        def last = yield
        def pair(a, b) = b
        def group(c) = pair((flag(c); 1), 2)
        def passed(c) = pair(1, last { flag(c); 8 })
        def tested(c) = last { c } ? 1 : 2
        def held(c) = pair(c, last { next 6 if c; 9 })
        def left(c) = last { next false if c; true } && c
        def looped(c) = pair(c, last { c = false while c; 5 })
        def empty(c) = pair(c, last { flag(c); nil })
        group(true)
        passed(true)
        tested(false)
        held(true)
        left(true)
        looped(true)
        empty(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool flag_1(::BareRuby::aot::Object*, bool);
        int32_t pair_2(::BareRuby::aot::Object*, int32_t, int32_t);
        int32_t pair_3(::BareRuby::aot::Object*, bool, int32_t);
        void pair_4(::BareRuby::aot::Object*, bool);
        int32_t group_5(::BareRuby::aot::Object*, bool);
        int32_t passed_6(::BareRuby::aot::Object*, bool);
        int32_t tested_7(::BareRuby::aot::Object*, bool);
        int32_t held_8(::BareRuby::aot::Object*, bool);
        bool left_9(::BareRuby::aot::Object*, bool);
        int32_t looped_10(::BareRuby::aot::Object*, bool);
        void empty_11(::BareRuby::aot::Object*, bool);
        bool flag_1(::BareRuby::aot::Object* self_12, bool b_13) {
          return b_13;
        }
        int32_t pair_2(::BareRuby::aot::Object* self_14, int32_t a_15, int32_t b_16) {
          return b_16;
        }
        int32_t pair_3(::BareRuby::aot::Object* self_17, bool a_18, int32_t b_19) {
          return b_19;
        }
        void pair_4(::BareRuby::aot::Object* self_20, bool a_21) {
        }
        int32_t group_5(::BareRuby::aot::Object* self_22, bool c_23) {
          return ::BareRuby::aot::pair_2(self_22, (::BareRuby::aot::flag_1(self_22, c_23), 1), 2);
        }
        int32_t passed_6(::BareRuby::aot::Object* self_24, bool c_25) {
          ::BareRuby::aot::Object* self_26{};
          return ::BareRuby::aot::pair_2(self_24, 1, (self_26 = self_24, (::BareRuby::aot::flag_1(self_24, c_25), 8)));
        }
        int32_t tested_7(::BareRuby::aot::Object* self_27, bool c_28) {
          ::BareRuby::aot::Object* self_29{};
          if ((self_29 = self_27, c_28)) {
            return 1;
          } else {
            return 2;
          }
        }
        int32_t held_8(::BareRuby::aot::Object* self_30, bool c_31) {
          ::BareRuby::aot::Object* self_32{};
          bool arg_33{};
          int32_t arg_34{};
          arg_33 = c_31;
          {
            self_32 = self_30;
            {
              if (c_31) {
                arg_34 = 6;
                goto end_1;
              }
              arg_34 = 9;
            }
            end_1:;
          }
          return ::BareRuby::aot::pair_3(self_30, arg_33, arg_34);
        }
        bool left_9(::BareRuby::aot::Object* self_35, bool c_36) {
          ::BareRuby::aot::Object* self_37{};
          bool value_38{};
          {
            self_37 = self_35;
            {
              if (c_36) {
                value_38 = false;
                goto end_2;
              }
              value_38 = true;
            }
            end_2:;
          }
          if (value_38) {
            return c_36;
          } else {
            return false;
          }
        }
        int32_t looped_10(::BareRuby::aot::Object* self_39, bool c_40) {
          ::BareRuby::aot::Object* self_41{};
          bool arg_42{};
          int32_t arg_43{};
          arg_42 = c_40;
          {
            self_41 = self_39;
            {
              while (c_40) {
                c_40 = false;
              }
              arg_43 = 5;
            }
          }
          return ::BareRuby::aot::pair_3(self_39, arg_42, arg_43);
        }
        void empty_11(::BareRuby::aot::Object* self_44, bool c_45) {
          ::BareRuby::aot::Object* self_46{};
          bool arg_47{};
          (arg_47 = c_45, (self_46 = self_44, static_cast<void>((::BareRuby::aot::flag_1(self_44, c_45), static_cast<void>(0)))), ::BareRuby::aot::pair_4(self_44, arg_47));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_48{&main_object};
            ::BareRuby::aot::group_5(self_48, true);
            ::BareRuby::aot::passed_6(self_48, true);
            ::BareRuby::aot::tested_7(self_48, false);
            ::BareRuby::aot::held_8(self_48, true);
            ::BareRuby::aot::left_9(self_48, true);
            ::BareRuby::aot::looped_10(self_48, true);
            ::BareRuby::aot::empty_11(self_48, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments and a return whose values are two statements in parentheses" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pick(n)
          return (n; 2.5)
        end
        a = (1; 2)
        b = (c = (a = 3; 4.5))
        d = pick(a = (c; 5))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        float pick_1(::BareRuby::aot::Object*, int32_t);
        float pick_1(::BareRuby::aot::Object* self_2, int32_t n_3) {
          n_3;
          return 2.5f;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int32_t a_5{};
            float b_6{};
            float c_7{};
            float d_8{};
            1;
            a_5 = 2;
            b_6 = (c_7 = (a_5 = 3, 4.5f));
            d_8 = ::BareRuby::aot::pick_1(self_4, (a_5 = (c_7, 5)));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with statements in the bodies of a class, a module and a singleton class between top-level statements" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        x = 1
        class Outer
          a = 2
          module Inner
            a = 2.5
          end
          a = 3
          class << self
            b = true
          end
        end
        x = 4
        class Outer
          a = 5
        end
        module Empty
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            int32_t x_2{};
            x_2 = 1;
            {
              int32_t a_3{};
              a_3 = 2;
              {
                float a_4{};
                a_4 = 2.5f;
              }
              a_3 = 3;
              {
                bool b_5{};
                b_5 = true;
              }
            }
            x_2 = 4;
            {
              int32_t a_6{};
              a_6 = 5;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with class, module and singleton class definitions whose values are used" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pass(k) = k
        a = class Foo
          3
        end
        b = module Util
          2.5
        end
        c = class << Foo
          true
        end
        d = e = class Foo
          def self.make = 4
          f = make
          f
        end
        g = pass(class Foo; 5; end)
        h = if class Foo; true; end then 1 else 2 end
        i = class Foo
        end
        $j = 6
        $j = class Foo
          def m = 1
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> j_3{};
        int32_t pass_1(::BareRuby::aot::Object*, int32_t);
        int32_t make_2();
        int32_t pass_1(::BareRuby::aot::Object* self_4, int32_t k_5) {
          return k_5;
        }
        int32_t make_2() {
          return 4;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_6{&main_object};
            int32_t a_7{};
            float b_8{};
            bool c_9{};
            int32_t d_10{};
            int32_t e_11{};
            int32_t g_12{};
            int32_t h_13{};
            int32_t arg_15{};
            bool value_16{};
            {
              a_7 = 3;
            }
            {
              b_8 = 2.5f;
            }
            {
              c_9 = true;
            }
            {
              int32_t f_14{};
              f_14 = ::BareRuby::aot::make_2();
              e_11 = f_14;
            }
            d_10 = e_11;
            {
              arg_15 = 5;
            }
            g_12 = ::BareRuby::aot::pass_1(self_6, arg_15);
            {
              value_16 = true;
            }
            if (value_16) {
              h_13 = 1;
            } else {
              h_13 = 2;
            }
            ::BareRuby::aot::j_3 = ::BareRuby::Nilable<int32_t>{true, 6};
            {
              ::BareRuby::aot::j_3 = ::BareRuby::Nilable<int32_t>{};
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with definitions whose bodies end with an include or an extend and whose values are used" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module M
        end
        $a = 6
        $a = class Foo
          3
          include M
        end
        $b = 7
        $b = module Util
          3
          extend M
        end
        $c = 8
        $c = class << Foo
          3
          include M
        end
        d = if class Foo; true; extend M; end then 1 else 2 end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> a_1{};
        ::BareRuby::Nilable<int32_t> b_2{};
        ::BareRuby::Nilable<int32_t> c_3{};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int32_t d_5{};
            ::BareRuby::aot::a_1 = ::BareRuby::Nilable<int32_t>{true, 6};
            {
              3;
              ::BareRuby::aot::a_1 = ::BareRuby::Nilable<int32_t>{};
            }
            ::BareRuby::aot::b_2 = ::BareRuby::Nilable<int32_t>{true, 7};
            {
              3;
              ::BareRuby::aot::b_2 = ::BareRuby::Nilable<int32_t>{};
            }
            ::BareRuby::aot::c_3 = ::BareRuby::Nilable<int32_t>{true, 8};
            {
              3;
              ::BareRuby::aot::c_3 = ::BareRuby::Nilable<int32_t>{};
            }
            {
              true;
            }
            d_5 = 2;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods of a class and a module themselves and with values that are a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Foo
          def self.make = 1
          def self.twice(n) = make
          def self.me = self
          class << self
            def pick(n, k) = k
          end
          a = make
        end
        module Util
          def self.flag? = true
        end
        def pass(k) = k
        b = Foo.twice(3)
        c = Foo
        d = c.make
        e = d ? Foo : nil
        f = Util.flag?
        g = Foo.pick(b, c)
        h = Foo ? 1 : 2
        i = Foo.me.make
        j = pass(e)
        k = e ? 1 : 2
        l = Foo.me && 5
        m = e || nil
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t make_1();
        int32_t twice_2(int32_t);
        void me_3();
        void pick_4(int32_t);
        bool flag_p_5();
        bool pass_6(::BareRuby::aot::Object*, bool);
        int32_t make_1() {
          return 1;
        }
        int32_t twice_2(int32_t n_7) {
          return ::BareRuby::aot::make_1();
        }
        void me_3() {
        }
        void pick_4(int32_t n_8) {
        }
        bool flag_p_5() {
          return true;
        }
        bool pass_6(::BareRuby::aot::Object* self_9, bool k_10) {
          return k_10;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            int32_t b_12{};
            int32_t d_13{};
            bool e_14{};
            bool f_15{};
            int32_t h_16{};
            int32_t i_17{};
            bool j_18{};
            int32_t k_19{};
            int32_t l_20{};
            bool m_21{};
            {
              int32_t a_22{};
              a_22 = ::BareRuby::aot::make_1();
            }
            b_12 = ::BareRuby::aot::twice_2(3);
            d_13 = ::BareRuby::aot::make_1();
            e_14 = true;
            f_15 = ::BareRuby::aot::flag_p_5();
            ::BareRuby::aot::pick_4(b_12);
            h_16 = 1;
            i_17 = (::BareRuby::aot::me_3(), ::BareRuby::aot::make_1());
            j_18 = ::BareRuby::aot::pass_6(self_11, e_14);
            if (e_14) {
              k_19 = 1;
            } else {
              k_19 = 2;
            }
            ::BareRuby::aot::me_3();
            l_20 = 5;
            if (e_14) {
              m_21 = true;
            } else {
              m_21 = false;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods added to Integer, Float and NilClass" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def me = self
          def pick(n) = n
          def again = pick(me)
        end
        class Float
          def me = self
        end
        class NilClass
          def none? = true
        end
        a = 5.me
        b = a.again
        c = 2.5.me
        d = nil.none?
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t me_1(int32_t);
        int32_t pick_2(int32_t, int32_t);
        int32_t again_3(int32_t);
        float me_4(float);
        bool none_p_5();
        int32_t me_1(int32_t self_6) {
          return self_6;
        }
        int32_t pick_2(int32_t self_7, int32_t n_8) {
          return n_8;
        }
        int32_t again_3(int32_t self_9) {
          return ::BareRuby::aot::pick_2(self_9, ::BareRuby::aot::me_1(self_9));
        }
        float me_4(float self_10) {
          return self_10;
        }
        bool none_p_5() {
          return true;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_11{&main_object};
            int32_t a_12{};
            int32_t b_13{};
            float c_14{};
            bool d_15{};
            a_12 = ::BareRuby::aot::me_1(5);
            b_13 = ::BareRuby::aot::again_3(a_12);
            c_14 = ::BareRuby::aot::me_4(2.5f);
            d_15 = ::BareRuby::aot::none_p_5();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with global variables that the top level, a method and the body of a module read and write" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def bump(n)
          $count = n
        end
        def add(a, b) = b
        $count = 1
        module Config
          $flag = true
          $kind = Config
        end
        $none = nil
        a = $count
        b = ($rate = 2.5)
        c = $unset
        d = add($count, bump(4))
        e = $count ? 1 : 2
        f = $kind || nil
        g = $flag || false
        h = ($none = nil)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> count_3{};
        uint8_t flag_4{2};
        bool kind_5{};
        ::BareRuby::Nilable<float> rate_6{};
        int32_t bump_1(::BareRuby::aot::Object*, int32_t);
        int32_t add_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, int32_t);
        int32_t bump_1(::BareRuby::aot::Object* self_7, int32_t n_8) {
          return (count_3 = ::BareRuby::Nilable<int32_t>{true, n_8}).value;
        }
        int32_t add_2(::BareRuby::aot::Object* self_9, ::BareRuby::Nilable<int32_t> a_10, int32_t b_11) {
          return b_11;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            ::BareRuby::Nilable<int32_t> a_13{};
            float b_14{};
            int32_t d_15{};
            int32_t e_16{};
            bool f_17{};
            bool g_18{};
            ::BareRuby::Nilable<int32_t> arg_19{};
            int32_t arg_20{};
            ::BareRuby::aot::count_3 = ::BareRuby::Nilable<int32_t>{true, 1};
            {
              ::BareRuby::aot::flag_4 = static_cast<uint8_t>(true);
              ::BareRuby::aot::kind_5 = true;
            }
            a_13 = ::BareRuby::aot::count_3;
            b_14 = (::BareRuby::aot::rate_6 = ::BareRuby::Nilable<float>{true, 2.5f}).value;
            d_15 = (arg_19 = ::BareRuby::aot::count_3, arg_20 = ::BareRuby::aot::bump_1(self_12, 4), ::BareRuby::aot::add_2(self_12, arg_19, arg_20));
            if (::BareRuby::aot::count_3.present) {
              e_16 = 1;
            } else {
              e_16 = 2;
            }
            if (::BareRuby::aot::kind_5) {
              f_17 = true;
            } else {
              f_17 = false;
            }
            if (::BareRuby::aot::flag_4 == 1) {
              g_18 = true;
            } else {
              g_18 = false;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with constants assigned at the top level, in bodies and through a class, each read from one place" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        LIMIT = 10
        module Config
          RATE = 2.5
          def self.rate = RATE
          class << self
            SIZE = 3
            def size = SIZE
          end
        end
        def config = Config
        def add(a, b) = b
        Config::DEPTH = 4
        ::TOP = 5
        config::WIDTH = 6
        NONE = nil
        K = Config
        a = Config.rate
        b = Config.size
        c = K::DEPTH
        d = ::TOP
        e = config::WIDTH
        f = (LAST = 7)
        g = K.rate
        h = add(LIMIT, (K2 = Config).size)
        i = NONE ? 1 : 2
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t LIMIT_5{};
        bool LIMIT_5_initialized{};
        float RATE_6{};
        bool RATE_6_initialized{};
        int32_t SIZE_7{};
        bool SIZE_7_initialized{};
        int32_t DEPTH_8{};
        bool DEPTH_8_initialized{};
        int32_t TOP_9{};
        bool TOP_9_initialized{};
        int32_t WIDTH_10{};
        bool WIDTH_10_initialized{};
        bool NONE_11_initialized{};
        bool K_12_initialized{};
        int32_t LAST_13{};
        bool LAST_13_initialized{};
        bool K2_14_initialized{};
        float rate_1();
        int32_t size_2();
        void config_3(::BareRuby::aot::Object*);
        int32_t add_4(::BareRuby::aot::Object*, int32_t, int32_t);
        float rate_1() {
          return (RATE_6_initialized ? RATE_6 : (std::terminate(), float{}));
        }
        int32_t size_2() {
          return (SIZE_7_initialized ? SIZE_7 : (std::terminate(), int32_t{}));
        }
        void config_3(::BareRuby::aot::Object* self_15) {
        }
        int32_t add_4(::BareRuby::aot::Object* self_16, int32_t a_17, int32_t b_18) {
          return b_18;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_19{&main_object};
            float a_20{};
            int32_t b_21{};
            int32_t c_22{};
            int32_t d_23{};
            int32_t e_24{};
            int32_t f_25{};
            float g_26{};
            int32_t h_27{};
            int32_t i_28{};
            int32_t arg_29{};
            int32_t arg_30{};
            ::BareRuby::aot::LIMIT_5 = 10;
            ::BareRuby::aot::LIMIT_5_initialized = true;
            {
              ::BareRuby::aot::RATE_6 = 2.5f;
              ::BareRuby::aot::RATE_6_initialized = true;
              {
                ::BareRuby::aot::SIZE_7 = 3;
                ::BareRuby::aot::SIZE_7_initialized = true;
              }
            }
            ::BareRuby::aot::DEPTH_8 = 4;
            ::BareRuby::aot::DEPTH_8_initialized = true;
            ::BareRuby::aot::TOP_9 = 5;
            ::BareRuby::aot::TOP_9_initialized = true;
            ::BareRuby::aot::config_3(self_19);
            ::BareRuby::aot::WIDTH_10 = 6;
            ::BareRuby::aot::WIDTH_10_initialized = true;
            ::BareRuby::aot::NONE_11_initialized = true;
            ::BareRuby::aot::K_12_initialized = true;
            a_20 = ::BareRuby::aot::rate_1();
            b_21 = ::BareRuby::aot::size_2();
            c_22 = ((::BareRuby::aot::K_12_initialized ? static_cast<void>(0) : std::terminate()), \
        (::BareRuby::aot::DEPTH_8_initialized ? ::BareRuby::aot::DEPTH_8 : (std::terminate(), int32_t{})));
            d_23 = (::BareRuby::aot::TOP_9_initialized ? ::BareRuby::aot::TOP_9 : (std::terminate(), int32_t{}));
            e_24 = (::BareRuby::aot::config_3(self_19), (::BareRuby::aot::WIDTH_10_initialized ? \
        ::BareRuby::aot::WIDTH_10 : (std::terminate(), int32_t{})));
            f_25 = (::BareRuby::aot::LAST_13 = 7, ::BareRuby::aot::LAST_13_initialized = true, ::BareRuby::aot::LAST_13);
            g_26 = ((::BareRuby::aot::K_12_initialized ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::rate_1());
            h_27 = (arg_29 = (::BareRuby::aot::LIMIT_5_initialized ? ::BareRuby::aot::LIMIT_5 : (std::terminate(), \
        int32_t{})), arg_30 = (::BareRuby::aot::K2_14_initialized = true, ::BareRuby::aot::size_2()), \
        ::BareRuby::aot::add_4(self_19, arg_29, arg_30));
            (::BareRuby::aot::NONE_11_initialized ? static_cast<void>(0) : std::terminate());
            i_28 = 2;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read and an assignment of constants through a method that returns a class or nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Foo
          A = 1
        end
        def foo(c) = c ? Foo : nil
        a = foo(true)::A
        foo(true)::B = 2
        b = Foo::B
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t A_2{};
        bool A_2_initialized{};
        int32_t B_3{};
        bool B_3_initialized{};
        bool foo_1(::BareRuby::aot::Object*, bool);
        bool foo_1(::BareRuby::aot::Object* self_4, bool c_5) {
          if (c_5) {
            return true;
          } else {
            return false;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_6{&main_object};
            int32_t a_7{};
            int32_t b_8{};
            {
              ::BareRuby::aot::A_2 = 1;
              ::BareRuby::aot::A_2_initialized = true;
            }
            a_7 = (::BareRuby::aot::foo_1(self_6, true), (::BareRuby::aot::A_2_initialized ? ::BareRuby::aot::A_2 : \
        (std::terminate(), int32_t{})));
            ::BareRuby::aot::foo_1(self_6, true);
            ::BareRuby::aot::B_3 = 2;
            ::BareRuby::aot::B_3_initialized = true;
            b_8 = (::BareRuby::aot::B_3_initialized ? ::BareRuby::aot::B_3 : (std::terminate(), int32_t{}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of constants that two or three classes assign and that a class and an assignment name" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        LIMIT = 10
        RATE = nil
        class Engine
        end
        class Base
          LIMIT = 20
        end
        class Outer < Base
          def self.limit = LIMIT
          def self.rate = RATE
          def self.engine = Engine
          a = limit
          LIMIT = 30
          RATE = 2.5
          Engine = nil
        end
        b = Outer.limit
        c = Outer.rate
        d = Outer.engine
        e = Outer::LIMIT
        f = Outer.rate ? 1 : 2
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t LIMIT_4{};
        bool LIMIT_4_initialized{};
        bool RATE_5_initialized{};
        int32_t LIMIT_6{};
        bool LIMIT_6_initialized{};
        int32_t LIMIT_7{};
        bool LIMIT_7_initialized{};
        float RATE_8{};
        bool RATE_8_initialized{};
        bool Engine_9_initialized{};
        int32_t limit_1();
        ::BareRuby::Nilable<float> rate_2();
        bool engine_3();
        int32_t limit_1() {
          return (LIMIT_7_initialized ? LIMIT_7 : (LIMIT_6_initialized ? LIMIT_6 : (LIMIT_4_initialized ? LIMIT_4 : \
        (std::terminate(), int32_t{}))));
        }
        ::BareRuby::Nilable<float> rate_2() {
          return (RATE_8_initialized ? ::BareRuby::Nilable<float>{true, RATE_8} : (RATE_5_initialized ? \
        ::BareRuby::Nilable<float>{} : (std::terminate(), ::BareRuby::Nilable<float>{})));
        }
        bool engine_3() {
          return (Engine_9_initialized ? false : true);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            int32_t b_11{};
            ::BareRuby::Nilable<float> c_12{};
            bool d_13{};
            int32_t e_14{};
            int32_t f_15{};
            ::BareRuby::aot::LIMIT_4 = 10;
            ::BareRuby::aot::LIMIT_4_initialized = true;
            ::BareRuby::aot::RATE_5_initialized = true;
            {
              ::BareRuby::aot::LIMIT_6 = 20;
              ::BareRuby::aot::LIMIT_6_initialized = true;
            }
            {
              int32_t a_16{};
              a_16 = ::BareRuby::aot::limit_1();
              ::BareRuby::aot::LIMIT_7 = 30;
              ::BareRuby::aot::LIMIT_7_initialized = true;
              ::BareRuby::aot::RATE_8 = 2.5f;
              ::BareRuby::aot::RATE_8_initialized = true;
              ::BareRuby::aot::Engine_9_initialized = true;
            }
            b_11 = ::BareRuby::aot::limit_1();
            c_12 = ::BareRuby::aot::rate_2();
            d_13 = ::BareRuby::aot::engine_3();
            e_14 = (::BareRuby::aot::LIMIT_7_initialized ? ::BareRuby::aot::LIMIT_7 : \
        (::BareRuby::aot::LIMIT_6_initialized ? ::BareRuby::aot::LIMIT_6 : (std::terminate(), int32_t{})));
            if ((::BareRuby::aot::rate_2()).present) {
              f_15 = 1;
            } else {
              f_15 = 2;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments of nil to the constants of a class and a module between reads of the constants" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Foo
        end
        module Bar
        end
        class Outer
          def self.foo = Foo
          a = foo
          Foo = nil
        end
        def foo = Foo
        b = foo
        Foo = nil
        c = foo
        d = Foo ? 1 : 2
        Foo ||= b
        Foo &&= nil
        e = (Foo = b)
        Bar = nil
        f = Bar ? 1 : 2
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool Foo_4{true};
        bool Bar_5{true};
        bool Foo_3_initialized{};
        bool foo_1();
        bool foo_2(::BareRuby::aot::Object*);
        bool foo_1() {
          return (Foo_3_initialized ? false : Foo_4);
        }
        bool foo_2(::BareRuby::aot::Object* self_6) {
          return Foo_4;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_7{&main_object};
            bool b_8{};
            bool c_9{};
            int32_t d_10{};
            bool e_11{};
            int32_t f_12{};
            {
              bool a_13{};
              a_13 = ::BareRuby::aot::foo_1();
              ::BareRuby::aot::Foo_3_initialized = true;
            }
            b_8 = ::BareRuby::aot::foo_2(self_7);
            ::BareRuby::aot::Foo_4 = false;
            c_9 = ::BareRuby::aot::foo_2(self_7);
            if (::BareRuby::aot::Foo_4) {
              d_10 = 1;
            } else {
              d_10 = 2;
            }
            if (!(::BareRuby::aot::Foo_4)) {
              ::BareRuby::aot::Foo_4 = b_8;
            }
            if (::BareRuby::aot::Foo_4) {
              ::BareRuby::aot::Foo_4 = false;
            }
            e_11 = (::BareRuby::aot::Foo_4 = b_8, ::BareRuby::aot::Foo_4);
            ::BareRuby::aot::Bar_5 = false;
            if (::BareRuby::aot::Bar_5) {
              f_12 = 1;
            } else {
              f_12 = 2;
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with class variables that one class assigns and that a class and its superclasses assign" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Counter
          @@total = 0
          @@last = nil
          def self.total = @@total
          class << self
            def reset = (@@total = 1)
          end
          def self.mark(n)
            @@seen = n
          end
        end
        class Child < Counter
          @@total = 7
          a = (@@total = 8)
          def self.child_total = @@total
          @@seen = nil
        end
        class Leaf < Child
          @@seen = 3
        end
        b = Counter.reset
        c = Child.child_total
        d = Counter.total
        Counter.mark(4)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t total_5{};
        bool total_5_initialized{};
        bool last_6_initialized{};
        ::BareRuby::Nilable<int32_t> seen_7{};
        bool seen_7_initialized{};
        int32_t total_8{};
        bool total_8_initialized{};
        ::BareRuby::Nilable<int32_t> seen_9{};
        bool seen_9_initialized{};
        ::BareRuby::Nilable<int32_t> seen_10{};
        bool seen_10_initialized{};
        int32_t total_1();
        int32_t reset_2();
        int32_t mark_3(int32_t);
        int32_t child_total_4();
        int32_t total_1() {
          return (total_5_initialized ? total_5 : (std::terminate(), int32_t{}));
        }
        int32_t reset_2() {
          return (total_5 = 1, total_5_initialized = true, total_5);
        }
        int32_t mark_3(int32_t n_11) {
          return (seen_7 = ::BareRuby::Nilable<int32_t>{true, n_11}, seen_7_initialized = true, seen_7.value);
        }
        int32_t child_total_4() {
          return (total_8_initialized ? (total_5_initialized ? (std::terminate(), int32_t{}) : total_8) : \
        (total_5_initialized ? total_5 : (std::terminate(), int32_t{})));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            int32_t b_13{};
            int32_t c_14{};
            int32_t d_15{};
            {
              ::BareRuby::aot::total_5 = 0;
              ::BareRuby::aot::total_5_initialized = true;
              ::BareRuby::aot::last_6_initialized = true;
            }
            {
              int32_t a_16{};
              int32_t assigned_17{};
              int32_t assigned_18{};
              assigned_17 = 7;
              if (::BareRuby::aot::total_8_initialized && ::BareRuby::aot::total_5_initialized) std::terminate();
              if (::BareRuby::aot::total_5_initialized) {
                ::BareRuby::aot::total_5 = assigned_17;
              } else {
                ::BareRuby::aot::total_8 = assigned_17;
                ::BareRuby::aot::total_8_initialized = true;
              }
              a_16 = (assigned_18 = 8, (!(::BareRuby::aot::total_8_initialized && \
        ::BareRuby::aot::total_5_initialized) ? static_cast<void>(0) : std::terminate()), \
        (::BareRuby::aot::total_5_initialized ? static_cast<void>(::BareRuby::aot::total_5 = assigned_18) : \
        static_cast<void>((::BareRuby::aot::total_8 = assigned_18, ::BareRuby::aot::total_8_initialized = true))), \
        assigned_18);
              if (::BareRuby::aot::seen_9_initialized && ::BareRuby::aot::seen_7_initialized) std::terminate();
              if (::BareRuby::aot::seen_7_initialized) {
                ::BareRuby::aot::seen_7 = ::BareRuby::Nilable<int32_t>{};
              } else {
                ::BareRuby::aot::seen_9 = ::BareRuby::Nilable<int32_t>{};
                ::BareRuby::aot::seen_9_initialized = true;
              }
            }
            {
              int32_t assigned_19{};
              assigned_19 = 3;
              if ((::BareRuby::aot::seen_10_initialized && ::BareRuby::aot::seen_9_initialized) || \
        (::BareRuby::aot::seen_10_initialized && ::BareRuby::aot::seen_7_initialized) || \
        (::BareRuby::aot::seen_9_initialized && ::BareRuby::aot::seen_7_initialized)) std::terminate();
              if (::BareRuby::aot::seen_9_initialized) {
                ::BareRuby::aot::seen_9 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
              } else if (::BareRuby::aot::seen_7_initialized) {
                ::BareRuby::aot::seen_7 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
              } else {
                ::BareRuby::aot::seen_10 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
                ::BareRuby::aot::seen_10_initialized = true;
              }
            }
            b_13 = ::BareRuby::aot::reset_2();
            c_14 = ::BareRuby::aot::child_total_4();
            d_15 = ::BareRuby::aot::total_1();
            ::BareRuby::aot::mark_3(4);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with or-assignments and and-assignments to constants and class variables as statements and as values" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pass(n) = n
        def config = Config
        module Config
        end
        LIMIT = nil
        LIMIT ||= 4
        RATE = 2
        RATE &&= 3
        FLAG = false
        a = (FLAG &&= true)
        b = pass(EXTRA ||= 5)
        c = (LIMIT &&= 6)
        config::DEPTH ||= 7
        Config ||= config
        class Counter
          @@total ||= 1
          def self.memo = @@memo ||= 8
        end
        class Child < Counter
          LIMIT ||= 9
          @@total ||= 10
          d = (@@total &&= 11)
        end
        e = Counter.memo
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> LIMIT_4{};
        bool LIMIT_4_initialized{};
        int32_t RATE_5{};
        bool RATE_5_initialized{};
        bool FLAG_6{};
        bool FLAG_6_initialized{};
        int32_t EXTRA_7{};
        bool EXTRA_7_initialized{};
        int32_t DEPTH_8{};
        bool DEPTH_8_initialized{};
        int32_t total_9{};
        bool total_9_initialized{};
        int32_t memo_10{};
        bool memo_10_initialized{};
        int32_t LIMIT_11{};
        bool LIMIT_11_initialized{};
        int32_t total_12{};
        bool total_12_initialized{};
        int32_t pass_1(::BareRuby::aot::Object*, int32_t);
        void config_2(::BareRuby::aot::Object*);
        int32_t memo_3();
        int32_t pass_1(::BareRuby::aot::Object* self_13, int32_t n_14) {
          return n_14;
        }
        void config_2(::BareRuby::aot::Object* self_15) {
        }
        int32_t memo_3() {
          if (memo_10_initialized) {
            return memo_10;
          } else {
            memo_10 = 8;
            memo_10_initialized = true;
            return memo_10;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_16{&main_object};
            bool a_17{};
            int32_t b_18{};
            ::BareRuby::Nilable<int32_t> c_19{};
            int32_t e_20{};
            ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{};
            ::BareRuby::aot::LIMIT_4_initialized = true;
            if (!(::BareRuby::aot::LIMIT_4_initialized && ::BareRuby::aot::LIMIT_4.present)) {
              ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{true, 4};
              ::BareRuby::aot::LIMIT_4_initialized = true;
            }
            ::BareRuby::aot::RATE_5 = 2;
            ::BareRuby::aot::RATE_5_initialized = true;
            if (!::BareRuby::aot::RATE_5_initialized) std::terminate();
            ::BareRuby::aot::RATE_5 = 3;
            ::BareRuby::aot::RATE_5_initialized = true;
            ::BareRuby::aot::FLAG_6 = false;
            ::BareRuby::aot::FLAG_6_initialized = true;
            if (!::BareRuby::aot::FLAG_6_initialized) std::terminate();
            if (::BareRuby::aot::FLAG_6) {
              ::BareRuby::aot::FLAG_6 = true;
              ::BareRuby::aot::FLAG_6_initialized = true;
              a_17 = ::BareRuby::aot::FLAG_6;
            } else {
              a_17 = false;
            }
            b_18 = ::BareRuby::aot::pass_1(self_16, (::BareRuby::aot::EXTRA_7_initialized ? ::BareRuby::aot::EXTRA_7 : (::BareRuby::aot::EXTRA_7 = 5, ::BareRuby::aot::EXTRA_7_initialized = true, ::BareRuby::aot::EXTRA_7)));
            if (!::BareRuby::aot::LIMIT_4_initialized) std::terminate();
            if (::BareRuby::aot::LIMIT_4.present) {
              ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{true, 6};
              ::BareRuby::aot::LIMIT_4_initialized = true;
              c_19 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::LIMIT_4.value};
            } else {
              c_19 = ::BareRuby::Nilable<int32_t>{};
            }
            ::BareRuby::aot::config_2(self_16);
            if (!(::BareRuby::aot::DEPTH_8_initialized)) {
              ::BareRuby::aot::DEPTH_8 = 7;
              ::BareRuby::aot::DEPTH_8_initialized = true;
            }
            if (!(true)) {
              ::BareRuby::aot::config_2(self_16);
            }
            {
              if (!(::BareRuby::aot::total_9_initialized)) {
                ::BareRuby::aot::total_9 = 1;
                ::BareRuby::aot::total_9_initialized = true;
              }
            }
            {
              int32_t d_21{};
              int32_t assigned_22{};
              int32_t assigned_23{};
              if (!((::BareRuby::aot::LIMIT_11_initialized ? true : ::BareRuby::aot::LIMIT_4_initialized && ::BareRuby::aot::LIMIT_4.present))) {
                ::BareRuby::aot::LIMIT_11 = 9;
                ::BareRuby::aot::LIMIT_11_initialized = true;
              }
              if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
              if (!((::BareRuby::aot::total_12_initialized ? true : ::BareRuby::aot::total_9_initialized))) {
                assigned_22 = 10;
                if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
                if (::BareRuby::aot::total_9_initialized) {
                  ::BareRuby::aot::total_9 = assigned_22;
                } else {
                  ::BareRuby::aot::total_12 = assigned_22;
                  ::BareRuby::aot::total_12_initialized = true;
                }
              }
              if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
              if (!::BareRuby::aot::total_12_initialized && !::BareRuby::aot::total_9_initialized) std::terminate();
              assigned_23 = 11;
              if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
              if (::BareRuby::aot::total_9_initialized) {
                ::BareRuby::aot::total_9 = assigned_23;
              } else {
                ::BareRuby::aot::total_12 = assigned_23;
                ::BareRuby::aot::total_12_initialized = true;
              }
              d_21 = assigned_23;
            }
            e_20 = ::BareRuby::aot::memo_3();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the values of assignments and or-assignments to global and class variables" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def set(c)
          $level = c ? (return 3) : 4
          5
        end
        class Memo
          def self.take(a, b) = b
          def self.get(c) = (@@value ||= c ? (return 6) : 7)
          def self.put(c, n)
            take(n, @@value = c ? (return 8) : 9)
          end
        end
        d = Memo.get(true)
        e = Memo.get(false)
        class Child < Memo
          @@value = 1
          def self.fill(c, n)
            take(n, @@value &&= c ? (return 2) : 3)
          end
        end
        a = set(true)
        b = set(false)
        f = Memo.put(false, 1)
        g = Child.fill(false, 1)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> level_7{};
        int32_t value_8{};
        bool value_8_initialized{};
        int32_t value_9{};
        bool value_9_initialized{};
        int32_t set_1(::BareRuby::aot::Object*, bool);
        int32_t take_2(int32_t, int32_t);
        int32_t take_3(int32_t, int32_t);
        int32_t get_4(bool);
        int32_t put_5(bool, int32_t);
        int32_t fill_6(bool, int32_t);
        int32_t set_1(::BareRuby::aot::Object* self_10, bool c_11) {
          if (c_11) {
            return 3;
          } else {
            level_7 = ::BareRuby::Nilable<int32_t>{true, 4};
          }
          return 5;
        }
        int32_t take_2(int32_t a_12, int32_t b_13) {
          return b_13;
        }
        int32_t take_3(int32_t a_14, int32_t b_15) {
          return b_15;
        }
        int32_t get_4(bool c_16) {
          if (value_8_initialized) {
            return value_8;
          } else {
            if (c_16) {
              return 6;
            } else {
              value_8 = 7;
            }
            value_8_initialized = true;
            return value_8;
          }
        }
        int32_t put_5(bool c_17, int32_t n_18) {
          int32_t arg_19{};
          int32_t arg_20{};
          arg_19 = n_18;
          if (c_17) {
            return 8;
          } else {
            value_8 = 9;
          }
          value_8_initialized = true;
          arg_20 = value_8;
          return ::BareRuby::aot::take_2(arg_19, arg_20);
        }
        int32_t fill_6(bool c_21, int32_t n_22) {
          int32_t arg_23{};
          int32_t arg_24{};
          int32_t assigned_25{};
          arg_23 = n_22;
          if (value_9_initialized && value_8_initialized) std::terminate();
          if (!value_9_initialized && !value_8_initialized) std::terminate();
          if (c_21) {
            return 2;
          } else {
            assigned_25 = 3;
          }
          if (value_9_initialized && value_8_initialized) std::terminate();
          if (value_8_initialized) {
            value_8 = assigned_25;
          } else {
            value_9 = assigned_25;
            value_9_initialized = true;
          }
          arg_24 = assigned_25;
          return ::BareRuby::aot::take_3(arg_23, arg_24);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_26{&main_object};
            int32_t d_27{};
            int32_t e_28{};
            int32_t a_29{};
            int32_t b_30{};
            int32_t f_31{};
            int32_t g_32{};
            d_27 = ::BareRuby::aot::get_4(true);
            e_28 = ::BareRuby::aot::get_4(false);
            {
              int32_t assigned_33{};
              assigned_33 = 1;
              if (::BareRuby::aot::value_9_initialized && ::BareRuby::aot::value_8_initialized) std::terminate();
              if (::BareRuby::aot::value_8_initialized) {
                ::BareRuby::aot::value_8 = assigned_33;
              } else {
                ::BareRuby::aot::value_9 = assigned_33;
                ::BareRuby::aot::value_9_initialized = true;
              }
            }
            a_29 = ::BareRuby::aot::set_1(self_26, true);
            b_30 = ::BareRuby::aot::set_1(self_26, false);
            f_31 = ::BareRuby::aot::put_5(false, 1);
            g_32 = ::BareRuby::aot::fill_6(false, 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of a constant through an if that returns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module Config
          RATE = 2
        end
        def rate(c)
          x = (c ? (return 1) : Config)::RATE
          x
        end
        a = rate(true)
        b = rate(false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t RATE_2{};
        bool RATE_2_initialized{};
        int32_t rate_1(::BareRuby::aot::Object*, bool);
        int32_t rate_1(::BareRuby::aot::Object* self_3, bool c_4) {
          int32_t x_5{};
          if (c_4) {
            return 1;
          } else {
          }
          x_5 = (RATE_2_initialized ? RATE_2 : (std::terminate(), int32_t{}));
          return x_5;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_6{&main_object};
            int32_t a_7{};
            int32_t b_8{};
            {
              ::BareRuby::aot::RATE_2 = 2;
              ::BareRuby::aot::RATE_2_initialized = true;
            }
            a_7 = ::BareRuby::aot::rate_1(self_6, true);
            b_8 = ::BareRuby::aot::rate_1(self_6, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that have a method both for the receiver and for nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def add(a, k: 5)
            a
          end
          def level = 2
        end
        class NilClass
          def add(a, b = 7, k: 1)
            k
          end
          def level = nil
        end
        def pick(c, v)
          c ? v : nil
        end
        x = pick(true, 3)
        a = x.add(1)
        b = x.add(a ? 4 : 5, k: pick(true, 6) ? 7 : 8)
        c = pick(false, 3).add(1, k: pick(false, 2) ? 9 : 10, k: 11)
        x.add(1)
        pick(true, 3).level
        d = pick(true, 3).level ? 1 : 2
        e = x.add(x = pick(false, 4))
        f = pick(true, 2).level.add(6)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> add_1(int32_t, ::BareRuby::Nilable<int32_t>);
        int32_t add_2(int32_t, int32_t, int32_t);
        int32_t add_3(int32_t, int32_t, int32_t);
        int32_t level_4(int32_t);
        int32_t add_5(::BareRuby::Nilable<int32_t>);
        int32_t add_6(int32_t, int32_t);
        int32_t add_7(int32_t, int32_t);
        void level_8();
        ::BareRuby::Nilable<int32_t> pick_9(::BareRuby::aot::Object*, bool, int32_t);
        ::BareRuby::Nilable<int32_t> add_1(int32_t self_10, ::BareRuby::Nilable<int32_t> a_11) {
          int32_t k_12{};
          k_12 = 5;
          return a_11;
        }
        int32_t add_2(int32_t self_13, int32_t a_14, int32_t k_15) {
          return a_14;
        }
        int32_t add_3(int32_t self_16, int32_t a_17, int32_t k_18) {
          return a_17;
        }
        int32_t level_4(int32_t self_19) {
          return 2;
        }
        int32_t add_5(::BareRuby::Nilable<int32_t> a_20) {
          int32_t b_21{};
          int32_t k_22{};
          k_22 = 1;
          b_21 = 7;
          return k_22;
        }
        int32_t add_6(int32_t a_23, int32_t k_24) {
          int32_t b_25{};
          b_25 = 7;
          return k_24;
        }
        int32_t add_7(int32_t a_26, int32_t k_27) {
          int32_t b_28{};
          b_28 = 7;
          return k_27;
        }
        void level_8() {
        }
        ::BareRuby::Nilable<int32_t> pick_9(::BareRuby::aot::Object* self_29, bool c_30, int32_t v_31) {
          if (c_30) {
            return ::BareRuby::Nilable<int32_t>{true, v_31};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_32{&main_object};
            ::BareRuby::Nilable<int32_t> x_33{};
            ::BareRuby::Nilable<int32_t> a_34{};
            int32_t b_35{};
            int32_t c_36{};
            int32_t d_37{};
            ::BareRuby::Nilable<int32_t> e_38{};
            ::BareRuby::Nilable<int32_t> f_39{};
            ::BareRuby::Nilable<int32_t> arg_40{};
            int32_t arg_41{};
            int32_t arg_42{};
            ::BareRuby::Nilable<int32_t> arg_43{};
            ::BareRuby::Nilable<int32_t> arg_44{};
            ::BareRuby::Nilable<int32_t> arg_45{};
            ::BareRuby::Nilable<int32_t> arg_46{};
            ::BareRuby::Nilable<int32_t> arg_47{};
            ::BareRuby::Nilable<int32_t> arg_48{};
            ::BareRuby::Nilable<int32_t> arg_49{};
            x_33 = ::BareRuby::aot::pick_9(self_32, true, 3);
            if (x_33.present) {
              a_34 = ::BareRuby::aot::add_1(x_33.value, ::BareRuby::Nilable<int32_t>{true, 1});
            } else {
              a_34 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 1})};
            }
            arg_40 = x_33;
            arg_41 = (a_34.present ? 4 : 5);
            arg_42 = ((::BareRuby::aot::pick_9(self_32, true, 6)).present ? 7 : 8);
            if (arg_40.present) {
              b_35 = ::BareRuby::aot::add_2(arg_40.value, arg_41, arg_42);
            } else {
              b_35 = ::BareRuby::aot::add_6(arg_41, arg_42);
            }
            arg_43 = ::BareRuby::aot::pick_9(self_32, false, 3);
            ((::BareRuby::aot::pick_9(self_32, false, 2)).present ? 9 : 10);
            if (arg_43.present) {
              c_36 = ::BareRuby::aot::add_3(arg_43.value, 1, 11);
            } else {
              c_36 = ::BareRuby::aot::add_7(1, 11);
            }
            if (x_33.present) {
              ::BareRuby::aot::add_1(x_33.value, ::BareRuby::Nilable<int32_t>{true, 1});
            } else {
              ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 1});
            }
            arg_44 = ::BareRuby::aot::pick_9(self_32, true, 3);
            if (arg_44.present) {
              ::BareRuby::aot::level_4(arg_44.value);
            } else {
              ::BareRuby::aot::level_8();
            }
            if (((arg_45 = ::BareRuby::aot::pick_9(self_32, true, 3), (arg_45.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_4(arg_45.value)} : (::BareRuby::aot::level_8(), ::BareRuby::Nilable<int32_t>{})))).present) {
              d_37 = 1;
            } else {
              d_37 = 2;
            }
            arg_46 = x_33;
            arg_47 = (x_33 = ::BareRuby::aot::pick_9(self_32, false, 4));
            if (arg_46.present) {
              e_38 = ::BareRuby::aot::add_1(arg_46.value, arg_47);
            } else {
              e_38 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(arg_47)};
            }
            arg_49 = (arg_48 = ::BareRuby::aot::pick_9(self_32, true, 2), (arg_48.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_4(arg_48.value)} : (::BareRuby::aot::level_8(), ::BareRuby::Nilable<int32_t>{})));
            if (arg_49.present) {
              f_39 = ::BareRuby::aot::add_1(arg_49.value, ::BareRuby::Nilable<int32_t>{true, 6});
            } else {
              f_39 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 6})};
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with calls that have a method only for the receiver or only for nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def twice = 6
          def flag = true
        end
        class NilClass
          def add(a) = a
        end
        class Foo
          def self.size = 5
        end
        def pick(c, v)
          c ? v : nil
        end
        def flagged(c)
          pick(c, 3).flag
        end
        a = pick(true, 3).twice
        b = pick(false, 3).add(4)
        x = pick(true, 7)
        x.twice
        c = pick(true, Foo).size
        d = flagged(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t twice_1(int32_t);
        bool flag_2(int32_t);
        int32_t add_3(int32_t);
        int32_t size_4();
        ::BareRuby::Nilable<int32_t> pick_5(::BareRuby::aot::Object*, bool, int32_t);
        bool pick_6(::BareRuby::aot::Object*, bool);
        bool flagged_7(::BareRuby::aot::Object*, bool);
        int32_t twice_1(int32_t self_8) {
          return 6;
        }
        bool flag_2(int32_t self_9) {
          return true;
        }
        int32_t add_3(int32_t a_10) {
          return a_10;
        }
        int32_t size_4() {
          return 5;
        }
        ::BareRuby::Nilable<int32_t> pick_5(::BareRuby::aot::Object* self_11, bool c_12, int32_t v_13) {
          if (c_12) {
            return ::BareRuby::Nilable<int32_t>{true, v_13};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        bool pick_6(::BareRuby::aot::Object* self_14, bool c_15) {
          if (c_15) {
            return true;
          } else {
            return false;
          }
        }
        bool flagged_7(::BareRuby::aot::Object* self_16, bool c_17) {
          ::BareRuby::Nilable<int32_t> arg_18{};
          return (arg_18 = ::BareRuby::aot::pick_5(self_16, c_17, 3), (arg_18.present ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::flag_2(arg_18.value));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_19{&main_object};
            int32_t a_20{};
            int32_t b_21{};
            ::BareRuby::Nilable<int32_t> x_22{};
            int32_t c_23{};
            bool d_24{};
            ::BareRuby::Nilable<int32_t> arg_25{};
            ::BareRuby::Nilable<int32_t> arg_26{};
            ::BareRuby::Nilable<int32_t> arg_27{};
            bool arg_28{};
            a_20 = (arg_25 = ::BareRuby::aot::pick_5(self_19, true, 3), (arg_25.present ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::twice_1(arg_25.value));
            b_21 = (arg_26 = ::BareRuby::aot::pick_5(self_19, false, 3), (!(arg_26.present) ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::add_3(4));
            x_22 = ::BareRuby::aot::pick_5(self_19, true, 7);
            (arg_27 = x_22, (arg_27.present ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::twice_1(arg_27.value));
            c_23 = (arg_28 = ::BareRuby::aot::pick_6(self_19, true), (arg_28 ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::size_4());
            d_24 = ::BareRuby::aot::flagged_7(self_19, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with safe navigation on receivers that may be nil, are nil or are never nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def add(a) = a
          def big = 2.5
          def flag = false
          def none = nil
        end
        class Bool
          def to_i = 1
        end
        class Foo
          def self.size = 5
        end
        def pick(c, v)
          c ? v : nil
        end
        def last(c)
          pick(c, 3)&.add(pick(true, 4) ? 5 : 6)
        end
        x = pick(true, 0)
        a = x&.add(1)
        b = pick(false, 3)&.big
        c = pick(true, 3)&.flag&.to_i
        d = pick(true, Foo)&.size
        e = nil&.add(pick(true, 4) ? 5 : 6)
        f = 4&.add(2)
        g = x&.none
        x&.add(3)
        pick(true, 3)&.add(4)
        h = x&.flag ? 1 : 2
        i = last(false)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t add_1(int32_t, int32_t);
        float big_2(int32_t);
        bool flag_3(int32_t);
        void none_4(int32_t);
        int32_t to_i_5(bool);
        int32_t size_6();
        ::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object*, bool, int32_t);
        bool pick_8(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> last_9(::BareRuby::aot::Object*, bool);
        int32_t add_1(int32_t self_10, int32_t a_11) {
          return a_11;
        }
        float big_2(int32_t self_12) {
          return 2.5f;
        }
        bool flag_3(int32_t self_13) {
          return false;
        }
        void none_4(int32_t self_14) {
        }
        int32_t to_i_5(bool self_15) {
          return 1;
        }
        int32_t size_6() {
          return 5;
        }
        ::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object* self_16, bool c_17, int32_t v_18) {
          if (c_17) {
            return ::BareRuby::Nilable<int32_t>{true, v_18};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        bool pick_8(::BareRuby::aot::Object* self_19, bool c_20) {
          if (c_20) {
            return true;
          } else {
            return false;
          }
        }
        ::BareRuby::Nilable<int32_t> last_9(::BareRuby::aot::Object* self_21, bool c_22) {
          ::BareRuby::Nilable<int32_t> arg_23{};
          arg_23 = ::BareRuby::aot::pick_7(self_21, c_22, 3);
          if (arg_23.present) {
            return ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_23.value, ((::BareRuby::aot::pick_7(self_21, true, 4)).present ? 5 : 6))};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_24{&main_object};
            ::BareRuby::Nilable<int32_t> x_25{};
            ::BareRuby::Nilable<int32_t> a_26{};
            ::BareRuby::Nilable<float> b_27{};
            ::BareRuby::Nilable<int32_t> c_28{};
            ::BareRuby::Nilable<int32_t> d_29{};
            int32_t f_30{};
            int32_t h_31{};
            ::BareRuby::Nilable<int32_t> i_32{};
            ::BareRuby::Nilable<int32_t> arg_33{};
            ::BareRuby::Nilable<int32_t> arg_34{};
            uint8_t arg_35{};
            bool arg_36{};
            ::BareRuby::Nilable<int32_t> arg_37{};
            x_25 = ::BareRuby::aot::pick_7(self_24, true, 0);
            if (x_25.present) {
              a_26 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(x_25.value, 1)};
            } else {
              a_26 = ::BareRuby::Nilable<int32_t>{};
            }
            arg_33 = ::BareRuby::aot::pick_7(self_24, false, 3);
            if (arg_33.present) {
              b_27 = ::BareRuby::Nilable<float>{true, ::BareRuby::aot::big_2(arg_33.value)};
            } else {
              b_27 = ::BareRuby::Nilable<float>{};
            }
            arg_35 = (arg_34 = ::BareRuby::aot::pick_7(self_24, true, 3), (arg_34.present ? static_cast<uint8_t>(::BareRuby::aot::flag_3(arg_34.value)) : 2));
            if (arg_35 != 2) {
              c_28 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::to_i_5(arg_35 == 1)};
            } else {
              c_28 = ::BareRuby::Nilable<int32_t>{};
            }
            arg_36 = ::BareRuby::aot::pick_8(self_24, true);
            if (arg_36) {
              d_29 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::size_6()};
            } else {
              d_29 = ::BareRuby::Nilable<int32_t>{};
            }
            f_30 = ::BareRuby::aot::add_1(4, 2);
            if (x_25.present) {
              ::BareRuby::aot::none_4(x_25.value);
            }
            if (x_25.present) {
              ::BareRuby::aot::add_1(x_25.value, 3);
            }
            arg_37 = ::BareRuby::aot::pick_7(self_24, true, 3);
            if (arg_37.present) {
              ::BareRuby::aot::add_1(arg_37.value, 4);
            }
            if (((x_25.present ? static_cast<uint8_t>(::BareRuby::aot::flag_3(x_25.value)) : 2)) == 1) {
              h_31 = 1;
            } else {
              h_31 = 2;
            }
            i_32 = ::BareRuby::aot::last_9(self_24, false);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to attributes as values and as statements" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def level = nil
          def level=(v)
            v ? true : false
          end
        end
        def pick(c, v)
          c ? v : nil
        end
        def put(v)
          3.level = v
        end
        def clear
          return (3.level = nil)
        end
        a = (3.level = 2)
        b = (pick(true, 1) ? 4 : 5).level = pick(true, 1) ? 6 : 7
        4.level = pick(true, 8) ? 9 : 10
        4.level = 11
        c = put(12)
        clear
        d = (4.level ||= 13)
        e = (4.level = nil)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        void level_1(int32_t);
        bool level_set_2(int32_t, int32_t);
        bool level_set_3(int32_t);
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
        int32_t put_5(::BareRuby::aot::Object*, int32_t);
        void clear_6(::BareRuby::aot::Object*);
        void level_1(int32_t self_7) {
        }
        bool level_set_2(int32_t self_8, int32_t v_9) {
          return true;
        }
        bool level_set_3(int32_t self_10) {
          return false;
        }
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_11, bool c_12, int32_t v_13) {
          if (c_12) {
            return ::BareRuby::Nilable<int32_t>{true, v_13};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t put_5(::BareRuby::aot::Object* self_14, int32_t v_15) {
          int32_t arg_16{};
          return (arg_16 = v_15, ::BareRuby::aot::level_set_2(3, arg_16), arg_16);
        }
        void clear_6(::BareRuby::aot::Object* self_17) {
          return static_cast<void>(::BareRuby::aot::level_set_3(3));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_18{&main_object};
            int32_t a_19{};
            int32_t b_20{};
            int32_t c_21{};
            int32_t d_22{};
            int32_t forwarded_23{};
            int32_t arg_24{};
            int32_t arg_25{};
            a_19 = (::BareRuby::aot::level_set_2(3, 2), 2);
            b_20 = (arg_24 = ((::BareRuby::aot::pick_4(self_18, true, 1)).present ? 4 : 5), arg_25 = ((::BareRuby::aot::pick_4(self_18, true, 1)).present ? 6 : 7), ::BareRuby::aot::level_set_2(arg_24, arg_25), arg_25);
            ::BareRuby::aot::level_set_2(4, ((::BareRuby::aot::pick_4(self_18, true, 8)).present ? 9 : 10));
            ::BareRuby::aot::level_set_2(4, 11);
            c_21 = ::BareRuby::aot::put_5(self_18, 12);
            ::BareRuby::aot::clear_6(self_18);
            {
              forwarded_23 = 4;
              ::BareRuby::aot::level_1(forwarded_23);
              d_22 = (::BareRuby::aot::level_set_2(forwarded_23, 13), 13);
            }
            ::BareRuby::aot::level_set_3(4);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to attributes of receivers that may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def level = 1
          def level=(v)
            nil
          end
        end
        class NilClass
          def level=(v)
            false
          end
        end
        def pick(c, v)
          c ? v : nil
        end
        x = pick(true, 3)
        a = (x.level = 1)
        b = (pick(false, 3).level = pick(true, 4) ? 5 : 6)
        x.level = 2
        c = (x&.level = 7)
        d = (pick(false, 3)&.level = pick(true, 4) ? 5 : 6)
        x&.level = 8
        e = (x&.level ||= 9)
        f = (x&.level &&= 10)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t level_1(int32_t);
        void level_set_2(int32_t, int32_t);
        bool level_set_3(int32_t);
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
        int32_t level_1(int32_t self_5) {
          return 1;
        }
        void level_set_2(int32_t self_6, int32_t v_7) {
        }
        bool level_set_3(int32_t v_8) {
          return false;
        }
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_9, bool c_10, int32_t v_11) {
          if (c_10) {
            return ::BareRuby::Nilable<int32_t>{true, v_11};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            ::BareRuby::Nilable<int32_t> x_13{};
            int32_t a_14{};
            int32_t b_15{};
            ::BareRuby::Nilable<int32_t> c_16{};
            ::BareRuby::Nilable<int32_t> d_17{};
            ::BareRuby::Nilable<int32_t> e_18{};
            ::BareRuby::Nilable<int32_t> f_19{};
            ::BareRuby::Nilable<int32_t> forwarded_20{};
            ::BareRuby::Nilable<int32_t> forwarded_21{};
            ::BareRuby::Nilable<int32_t> arg_22{};
            int32_t arg_23{};
            ::BareRuby::Nilable<int32_t> arg_24{};
            int32_t arg_25{};
            ::BareRuby::Nilable<int32_t> left_26{};
            x_13 = ::BareRuby::aot::pick_4(self_12, true, 3);
            if (x_13.present) {
              a_14 = (::BareRuby::aot::level_set_2(x_13.value, 1), 1);
            } else {
              a_14 = (::BareRuby::aot::level_set_3(1), 1);
            }
            arg_22 = ::BareRuby::aot::pick_4(self_12, false, 3);
            arg_23 = ((::BareRuby::aot::pick_4(self_12, true, 4)).present ? 5 : 6);
            if (arg_22.present) {
              b_15 = (::BareRuby::aot::level_set_2(arg_22.value, arg_23), arg_23);
            } else {
              b_15 = (::BareRuby::aot::level_set_3(arg_23), arg_23);
            }
            if (x_13.present) {
              ::BareRuby::aot::level_set_2(x_13.value, 2);
            } else {
              ::BareRuby::aot::level_set_3(2);
            }
            if (x_13.present) {
              c_16 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(x_13.value, 7), 7)};
            } else {
              c_16 = ::BareRuby::Nilable<int32_t>{};
            }
            arg_24 = ::BareRuby::aot::pick_4(self_12, false, 3);
            if (arg_24.present) {
              d_17 = ::BareRuby::Nilable<int32_t>{true, (arg_25 = ((::BareRuby::aot::pick_4(self_12, true, 4)).present ? 5 : 6), ::BareRuby::aot::level_set_2(arg_24.value, arg_25), arg_25)};
            } else {
              d_17 = ::BareRuby::Nilable<int32_t>{};
            }
            if (x_13.present) {
              ::BareRuby::aot::level_set_2(x_13.value, 8);
            }
            {
              forwarded_20 = x_13;
              if ((left_26 = (forwarded_20.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_1(forwarded_20.value)} : ::BareRuby::Nilable<int32_t>{})).present) {
                e_18 = ::BareRuby::Nilable<int32_t>{true, left_26.value};
              } else {
                if (forwarded_20.present) {
                  e_18 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(forwarded_20.value, 9), 9)};
                } else {
                  e_18 = ::BareRuby::Nilable<int32_t>{};
                }
              }
            }
            {
              forwarded_21 = x_13;
              if (((forwarded_21.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_1(forwarded_21.value)} : ::BareRuby::Nilable<int32_t>{})).present) {
                if (forwarded_21.present) {
                  f_19 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(forwarded_21.value, 10), 10)};
                } else {
                  f_19 = ::BareRuby::Nilable<int32_t>{};
                }
              } else {
                f_19 = ::BareRuby::Nilable<int32_t>{};
              }
            }
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the receivers and arguments of calls whose receivers may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def add(a) = a
          def level=(v)
            true
          end
        end
        class NilClass
          def add(a) = a
        end
        def pick(c, v)
          c ? v : nil
        end
        def both(c, d)
          x = pick(c, 3).add(d ? (return 1) : 2)
          x
        end
        def safe(c, d)
          x = pick(c, 3)&.add(d ? (return 1) : 2)
          x
        end
        def receiver(c, d)
          (c ? (d ? (return 1) : 2) : nil)&.add(3)
        end
        def assign(c, d)
          pick(c, 3)&.level = (d ? (return 1) : 2)
        end
        def never(d)
          x = nil&.add(d ? (return 1) : 2)
          x ? 3 : 4
        end
        a = both(true, true)
        b = both(false, false)
        c = safe(true, true)
        d = safe(false, true)
        e = receiver(true, true)
        f = receiver(false, true)
        g = assign(true, false)
        h = assign(false, true)
        i = never(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t add_1(int32_t, int32_t);
        bool level_set_2(int32_t, int32_t);
        int32_t add_3(int32_t);
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
        int32_t both_5(::BareRuby::aot::Object*, bool, bool);
        ::BareRuby::Nilable<int32_t> safe_6(::BareRuby::aot::Object*, bool, bool);
        ::BareRuby::Nilable<int32_t> receiver_7(::BareRuby::aot::Object*, bool, bool);
        ::BareRuby::Nilable<int32_t> assign_8(::BareRuby::aot::Object*, bool, bool);
        int32_t never_9(::BareRuby::aot::Object*, bool);
        int32_t add_1(int32_t self_10, int32_t a_11) {
          return a_11;
        }
        bool level_set_2(int32_t self_12, int32_t v_13) {
          return true;
        }
        int32_t add_3(int32_t a_14) {
          return a_14;
        }
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_15, bool c_16, int32_t v_17) {
          if (c_16) {
            return ::BareRuby::Nilable<int32_t>{true, v_17};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t both_5(::BareRuby::aot::Object* self_18, bool c_19, bool d_20) {
          int32_t x_21{};
          ::BareRuby::Nilable<int32_t> arg_22{};
          int32_t arg_23{};
          arg_22 = ::BareRuby::aot::pick_4(self_18, c_19, 3);
          if (d_20) {
            return 1;
          } else {
            arg_23 = 2;
          }
          if (arg_22.present) {
            x_21 = ::BareRuby::aot::add_1(arg_22.value, arg_23);
          } else {
            x_21 = ::BareRuby::aot::add_3(arg_23);
          }
          return x_21;
        }
        ::BareRuby::Nilable<int32_t> safe_6(::BareRuby::aot::Object* self_24, bool c_25, bool d_26) {
          ::BareRuby::Nilable<int32_t> x_27{};
          ::BareRuby::Nilable<int32_t> arg_28{};
          int32_t arg_29{};
          arg_28 = ::BareRuby::aot::pick_4(self_24, c_25, 3);
          if (arg_28.present) {
            if (d_26) {
              return ::BareRuby::Nilable<int32_t>{true, 1};
            } else {
              arg_29 = 2;
            }
            x_27 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_28.value, arg_29)};
          } else {
            x_27 = ::BareRuby::Nilable<int32_t>{};
          }
          return x_27;
        }
        ::BareRuby::Nilable<int32_t> receiver_7(::BareRuby::aot::Object* self_30, bool c_31, bool d_32) {
          ::BareRuby::Nilable<int32_t> arg_33{};
          if (c_31) {
            if (d_32) {
              return ::BareRuby::Nilable<int32_t>{true, 1};
            } else {
              arg_33 = ::BareRuby::Nilable<int32_t>{true, 2};
            }
          } else {
            arg_33 = ::BareRuby::Nilable<int32_t>{};
          }
          if (arg_33.present) {
            return ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_33.value, 3)};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int32_t> assign_8(::BareRuby::aot::Object* self_34, bool c_35, bool d_36) {
          ::BareRuby::Nilable<int32_t> arg_37{};
          int32_t arg_38{};
          arg_37 = ::BareRuby::aot::pick_4(self_34, c_35, 3);
          if (arg_37.present) {
            if (d_36) {
              return ::BareRuby::Nilable<int32_t>{true, 1};
            } else {
              arg_38 = 2;
            }
            return ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(arg_37.value, arg_38), arg_38)};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t never_9(::BareRuby::aot::Object* self_39, bool d_40) {
          return 4;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_41{&main_object};
            int32_t a_42{};
            int32_t b_43{};
            ::BareRuby::Nilable<int32_t> c_44{};
            ::BareRuby::Nilable<int32_t> d_45{};
            ::BareRuby::Nilable<int32_t> e_46{};
            ::BareRuby::Nilable<int32_t> f_47{};
            ::BareRuby::Nilable<int32_t> g_48{};
            ::BareRuby::Nilable<int32_t> h_49{};
            int32_t i_50{};
            a_42 = ::BareRuby::aot::both_5(self_41, true, true);
            b_43 = ::BareRuby::aot::both_5(self_41, false, false);
            c_44 = ::BareRuby::aot::safe_6(self_41, true, true);
            d_45 = ::BareRuby::aot::safe_6(self_41, false, true);
            e_46 = ::BareRuby::aot::receiver_7(self_41, true, true);
            f_47 = ::BareRuby::aot::receiver_7(self_41, false, true);
            g_48 = ::BareRuby::aot::assign_8(self_41, true, false);
            h_49 = ::BareRuby::aot::assign_8(self_41, false, true);
            i_50 = ::BareRuby::aot::never_9(self_41, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with statements after a return, a break, a next and an if whose branches all return" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def unused = 1
        def pick(c)
          if c
            return 1
          else
            return 2
          end
          missing
        end
        def early(n)
          return n
          unused
          x = missing
        end
        def loops(c)
          while c
            break
            missing
          end
          until c
            c = true
            next
            missing
          end
          3
        end
        def choose(c)
          case
          when c then return 1
          else return 2
          end
          missing
        end
        pick(true)
        early(4)
        loops(true)
        choose(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t pick_1(::BareRuby::aot::Object*, bool);
        int32_t early_2(::BareRuby::aot::Object*, int32_t);
        int32_t loops_3(::BareRuby::aot::Object*, bool);
        int32_t choose_4(::BareRuby::aot::Object*, bool);
        int32_t pick_1(::BareRuby::aot::Object* self_5, bool c_6) {
          if (c_6) {
            return 1;
          } else {
            return 2;
          }
        }
        int32_t early_2(::BareRuby::aot::Object* self_7, int32_t n_8) {
          return n_8;
        }
        int32_t loops_3(::BareRuby::aot::Object* self_9, bool c_10) {
          while (c_10) {
            break;
          }
          while (!(c_10)) {
            c_10 = true;
            continue;
          }
          return 3;
        }
        int32_t choose_4(::BareRuby::aot::Object* self_11, bool c_12) {
          if (c_12) {
            return 1;
          } else {
            return 2;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            ::BareRuby::aot::pick_1(self_13, true);
            ::BareRuby::aot::early_2(self_13, 4);
            ::BareRuby::aot::loops_3(self_13, true);
            ::BareRuby::aot::choose_4(self_13, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs, && and ||, an and-assignment and loops of which only one side can run" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def yes(c) = c
        def take(n) = n
        def log = 1
        NONE = nil
        missing if false
        a = nil && missing
        b = false && missing
        c = 5 || missing
        d = true || missing
        e = (log; nil) && missing
        if nil
          missing
        elsif yes(false)
          f = 4
        else
          f = 5
        end
        if yes(true)
          f = 6
        elsif (log; false)
          missing
        else
          f = 7
        end
        g = take(false ? missing : 8)
        h = take((log; nil) ? missing : 9)
        i = take(log || missing)
        NONE &&= missing
        j = (NONE &&= missing)
        missing while false
        while (log; nil)
          missing
        end
        missing until true
        log || missing
        5 || missing
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool NONE_4_initialized{};
        bool yes_1(::BareRuby::aot::Object*, bool);
        int32_t take_2(::BareRuby::aot::Object*, int32_t);
        int32_t log_3(::BareRuby::aot::Object*);
        bool yes_1(::BareRuby::aot::Object* self_5, bool c_6) {
          return c_6;
        }
        int32_t take_2(::BareRuby::aot::Object* self_7, int32_t n_8) {
          return n_8;
        }
        int32_t log_3(::BareRuby::aot::Object* self_9) {
          return 1;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            bool b_11{};
            int32_t c_12{};
            bool d_13{};
            int32_t f_14{};
            int32_t g_15{};
            int32_t h_16{};
            int32_t i_17{};
            ::BareRuby::aot::NONE_4_initialized = true;
            b_11 = false;
            c_12 = 5;
            d_13 = true;
            ::BareRuby::aot::log_3(self_10);
            if (::BareRuby::aot::yes_1(self_10, false)) {
              f_14 = 4;
            } else {
              f_14 = 5;
            }
            if (::BareRuby::aot::yes_1(self_10, true)) {
              f_14 = 6;
            } else {
              ::BareRuby::aot::log_3(self_10);
              f_14 = 7;
            }
            g_15 = ::BareRuby::aot::take_2(self_10, 8);
            h_16 = ::BareRuby::aot::take_2(self_10, (::BareRuby::aot::log_3(self_10), 9));
            i_17 = ::BareRuby::aot::take_2(self_10, ::BareRuby::aot::log_3(self_10));
            if (!::BareRuby::aot::NONE_4_initialized) std::terminate();
            if (!::BareRuby::aot::NONE_4_initialized) std::terminate();
            ::BareRuby::aot::log_3(self_10);
            ::BareRuby::aot::log_3(self_10);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arguments that return in calls whose receivers may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          def add(n) = n
        end
        class NilClass
          def add(n) = 0
        end
        def log = 1
        def maybe(c) = c ? 1 : nil
        def safe(c)
          maybe(c)&.add((return 2; 0))
          3
        end
        def both(c)
          maybe(c).add((return 4; 0))
          missing
        end
        def picked(c) = log.add(maybe(c)&.add((return 5; 0)) ? 1 : 2)
        safe(true)
        both(true)
        picked(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t add_1(int32_t, int32_t);
        int32_t log_2(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> maybe_3(::BareRuby::aot::Object*, bool);
        int32_t safe_4(::BareRuby::aot::Object*, bool);
        int32_t both_5(::BareRuby::aot::Object*, bool);
        int32_t picked_6(::BareRuby::aot::Object*, bool);
        int32_t add_1(int32_t self_7, int32_t n_8) {
          return n_8;
        }
        int32_t log_2(::BareRuby::aot::Object* self_9) {
          return 1;
        }
        ::BareRuby::Nilable<int32_t> maybe_3(::BareRuby::aot::Object* self_10, bool c_11) {
          if (c_11) {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t safe_4(::BareRuby::aot::Object* self_12, bool c_13) {
          ::BareRuby::Nilable<int32_t> arg_14{};
          arg_14 = ::BareRuby::aot::maybe_3(self_12, c_13);
          if (arg_14.present) {
            {
              return 2;
            }
          }
          return 3;
        }
        int32_t both_5(::BareRuby::aot::Object* self_15, bool c_16) {
          ::BareRuby::aot::maybe_3(self_15, c_16);
          {
            return 4;
          }
        }
        int32_t picked_6(::BareRuby::aot::Object* self_17, bool c_18) {
          int32_t arg_19{};
          int32_t arg_20{};
          ::BareRuby::Nilable<int32_t> arg_21{};
          arg_19 = ::BareRuby::aot::log_2(self_17);
          arg_21 = ::BareRuby::aot::maybe_3(self_17, c_18);
          if (arg_21.present) {
            {
              return 5;
            }
          }
          arg_20 = 2;
          return ::BareRuby::aot::add_1(arg_19, arg_20);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::aot::safe_4(self_22, true);
            ::BareRuby::aot::both_5(self_22, true);
            ::BareRuby::aot::picked_6(self_22, true);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with values that return or break before the expressions around them use them" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def log = 1
        def each_one = yield
        def argument(n) = missing(log, n, (return 2; 0), missing)
        def receiver = (return 3; 0).missing
        def assigned
          x = (return 4; 0)
          missing
        end
        def expanded(n) = missing(each_one { return n })
        def left = (return 5; 0) && missing
        def predicate
          if (return 6; 0) then missing else missing end
        end
        def chosen(c)
          x = 0
          if c
            x = 1
          elsif (return 7; 0)
            missing
          else
            missing
          end
          x
        end
        def picked(c)
          case
          when c then 1
          when (return 8; 0), missing then missing
          else missing
          end
        end
        def second(c)
          case
          when c, (return 9; 0) then 1
          when missing then missing
          else missing
          end
        end
        def looped
          while (return 10; 0)
            missing
          end
          missing
        end
        def stopped
          while (break; 0)
            missing
          end
          11
        end
        def omitted(n = (return 12; 0)) = missing
        def returned
          return (return 13; 0)
        end
        class Memo
          def self.get = (@@value ||= (return 14; 0))
          def self.set = @@value = 15
        end
        argument(1)
        receiver
        assigned
        expanded(1)
        left
        predicate
        chosen(true)
        picked(true)
        second(true)
        looped
        stopped
        omitted
        returned
        Memo.get
        Memo.set
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> value_17{};
        bool value_17_initialized{};
        int32_t log_1(::BareRuby::aot::Object*);
        int32_t argument_2(::BareRuby::aot::Object*, int32_t);
        int32_t receiver_3(::BareRuby::aot::Object*);
        int32_t assigned_4(::BareRuby::aot::Object*);
        int32_t expanded_5(::BareRuby::aot::Object*, int32_t);
        int32_t left_6(::BareRuby::aot::Object*);
        int32_t predicate_7(::BareRuby::aot::Object*);
        int32_t chosen_8(::BareRuby::aot::Object*, bool);
        int32_t picked_9(::BareRuby::aot::Object*, bool);
        int32_t second_10(::BareRuby::aot::Object*, bool);
        int32_t looped_11(::BareRuby::aot::Object*);
        int32_t stopped_12(::BareRuby::aot::Object*);
        int32_t omitted_13(::BareRuby::aot::Object*);
        ::BareRuby::Nilable<int32_t> returned_14(::BareRuby::aot::Object*);
        int32_t get_15();
        int32_t set_16();
        int32_t log_1(::BareRuby::aot::Object* self_18) {
          return 1;
        }
        int32_t argument_2(::BareRuby::aot::Object* self_19, int32_t n_20) {
          ::BareRuby::aot::log_1(self_19);
          {
            return 2;
          }
        }
        int32_t receiver_3(::BareRuby::aot::Object* self_21) {
          return 3;
        }
        int32_t assigned_4(::BareRuby::aot::Object* self_22) {
          return 4;
        }
        int32_t expanded_5(::BareRuby::aot::Object* self_23, int32_t n_24) {
          ::BareRuby::aot::Object* self_25{};
          {
            self_25 = self_23;
            {
              return n_24;
            }
          }
        }
        int32_t left_6(::BareRuby::aot::Object* self_26) {
          return 5;
        }
        int32_t predicate_7(::BareRuby::aot::Object* self_27) {
          return 6;
        }
        int32_t chosen_8(::BareRuby::aot::Object* self_28, bool c_29) {
          int32_t x_30{};
          x_30 = 0;
          if (c_29) {
            x_30 = 1;
          } else {
            return 7;
          }
          return x_30;
        }
        int32_t picked_9(::BareRuby::aot::Object* self_31, bool c_32) {
          if (c_32) {
            return 1;
          } else {
            {
              return 8;
            }
          }
        }
        int32_t second_10(::BareRuby::aot::Object* self_33, bool c_34) {
          if (!(c_34)) {
            {
              return 9;
            }
          }
          return 1;
        }
        int32_t looped_11(::BareRuby::aot::Object* self_35) {
          while (true) {
            return 10;
          }
        }
        int32_t stopped_12(::BareRuby::aot::Object* self_36) {
          while (true) {
            break;
          }
          return 11;
        }
        int32_t omitted_13(::BareRuby::aot::Object* self_37) {
          return 12;
        }
        ::BareRuby::Nilable<int32_t> returned_14(::BareRuby::aot::Object* self_38) {
          return ::BareRuby::Nilable<int32_t>{true, 13};
        }
        int32_t get_15() {
          if (value_17_initialized && value_17.present) {
            return value_17.value;
          } else {
            return 14;
          }
        }
        int32_t set_16() {
          return (value_17 = ::BareRuby::Nilable<int32_t>{true, 15}, value_17_initialized = true, value_17.value);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_39{&main_object};
            ::BareRuby::aot::argument_2(self_39, 1);
            ::BareRuby::aot::receiver_3(self_39);
            ::BareRuby::aot::assigned_4(self_39);
            ::BareRuby::aot::expanded_5(self_39, 1);
            ::BareRuby::aot::left_6(self_39);
            ::BareRuby::aot::predicate_7(self_39);
            ::BareRuby::aot::chosen_8(self_39, true);
            ::BareRuby::aot::picked_9(self_39, true);
            ::BareRuby::aot::second_10(self_39, true);
            ::BareRuby::aot::looped_11(self_39);
            ::BareRuby::aot::stopped_12(self_39);
            ::BareRuby::aot::omitted_13(self_39);
            ::BareRuby::aot::returned_14(self_39);
            ::BareRuby::aot::get_15();
            ::BareRuby::aot::set_16();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with returns at the top level of two files that run one after the other" do
      let(:first_source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def yes(c) = c
        def take(n) = n
        def each_one = yield
        x = 1
        return
        missing
      RUBY
      let(:first_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("first.rb").run.result }
      let(:source) { <<~RUBY }
        a = 1
        return if yes(false)
        while yes(false)
          return take(2)
        end
        each_one { return if yes(false) }
        b = 3
        return (take(4); 5)
        missing
      RUBY

      before do
        File.write("first.rb", first_source)
        created_ast.root.programs.insert_after(first_ast.root.programs.after.detach)
      end

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        bool yes_1(::BareRuby::aot::Object*, bool);
        int32_t take_2(::BareRuby::aot::Object*, int32_t);
        bool yes_1(::BareRuby::aot::Object* self_3, bool c_4) {
          return c_4;
        }
        int32_t take_2(::BareRuby::aot::Object* self_5, int32_t n_6) {
          return n_6;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_7{&main_object};
            int32_t x_8{};
            x_8 = 1;
            goto end_1;
          }
          end_1:;
          {
            ::BareRuby::aot::Object* self_9{&main_object};
            int32_t a_10{};
            int32_t b_11{};
            ::BareRuby::aot::Object* self_12{};
            a_10 = 1;
            if (::BareRuby::aot::yes_1(self_9, false)) {
              goto end_2;
            }
            while (::BareRuby::aot::yes_1(self_9, false)) {
              ::BareRuby::aot::take_2(self_9, 2);
              goto end_2;
            }
            {
              self_12 = self_9;
              {
                if (::BareRuby::aot::yes_1(self_9, false)) {
                  goto end_2;
                }
              }
            }
            b_11 = 3;
            ::BareRuby::aot::take_2(self_9, 4);
            goto end_2;
          }
          end_2:;
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a call of a method that is not defined" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a call of a method that the class of its receiver does not define" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        5.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method in a method that a statement reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def outer
          missing
        end
        def inner = missing
        outer
        inner
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method after ways that return, break and never run" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def late(c)
          return 1 if c
          while c
            break
            unknown
          end
          unknown if false
          nil && unknown
          5 || unknown
          missing
        end
        late(true)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:14: no definition of 'missing' accepts this call") }
    end

    context "with an operator whose native definitions do not take the type of its argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          Primitive.native_def("+", { function: "add", parameters: { self: Int, other: Int }, returns: Int })
        end
        1 + 2
        1 + nil
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of '+' accepts this call") }
    end

    context "with a call of a method that neither the class of its receiver nor NilClass defines" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def maybe(c) = c ? 1 : nil
        a = maybe(true)
        a.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a safe navigation call of an undefined method on a receiver that is never nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        5&.missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no definition of 'missing' accepts this call") }
    end

    context "with an ensure that calls an undefined method after a rescue that no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        begin
          1
        rescue
          unknown
        ensure
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:10: no definition of 'missing' accepts this call") }
    end

    context "with a rescue that an exception reaches and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        begin
          raise RuntimeError, "a"
          unknown
        rescue RuntimeError
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:17: no definition of 'missing' accepts this call") }
    end

    context "with a call of an undefined method after a begin whose ways all return or raise" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        def ended
          begin
            raise RuntimeError, "a"
          rescue RuntimeError
            return 1
          end
          unknown
        end
        ended
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:22: no definition of 'missing' accepts this call") }
    end

    context "with a call that passes fewer arguments than the method requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b) = 1
        pair(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 2)") }
    end

    context "with a call that passes more arguments than a method with default values takes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b = 1) = 1
        pair(1, 2, 3)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 3, expected 1..2)") }
    end

    context "with a call that lacks a required keyword" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k:) = 1
        key
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: missing keyword: :k") }
    end

    context "with a call that lacks two required keywords" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def keys(k:, l:, m: 1) = 1
        keys
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: missing keywords: :k, :l") }
    end

    context "with a call that passes a keyword that the method does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k: 1) = 1
        key(k: 1, z: 2)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: unknown keyword: :z") }
    end

    context "with a call that passes two keywords that the method does not take" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def key(k: 1) = 1
        key(z: 2, y: 3)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: unknown keywords: :z, :y") }
    end

    context "with a call that a method that forwards its arguments passes on" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pair(a, b) = 1
        def forward(...) = pair(...)
        forward(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 2)") }
    end

    context "with a call that passes too few arguments before the parameters of a method that forwards the rest" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def one(a) = 1
        def forward(a, ...) = one(...)
        forward
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: wrong number of arguments (given 0, expected 1+)") }
    end

    context "with a call that passes a block to a method that does not take its arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one(1) { missing }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 0)") }
    end

    context "with a read of a constant that nothing assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        Nope
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant Nope") }
    end

    context "with a read of a constant that the class before it does not have" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
        end
        Memo::Nope
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: cannot resolve constant Nope") }
    end

    context "with a read of a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with an assignment to a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X = 2
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with an ||= to a constant of a value that is not a class" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        1::X ||= 2
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: cannot resolve constant X") }
    end

    context "with a read of a class variable that nothing assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          def self.get = @@value
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: uninitialized class variable @@value") }
    end

    context "with an &&= to a class variable that nothing else assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          @@value &&= 1
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: uninitialized class variable @@value") }
    end

    context "with an assignment to a class variable at the top level" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        @@value = 1
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: class variable access from toplevel") }
    end

    context "with an ||= to a class variable at the top level" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        @@value ||= 1
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: class variable access from toplevel") }
    end

    context "with a super that no superclass answers" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Memo
          def self.get
            super
          end
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no superclass method for super accepts this call") }
    end

    context "with a super that passes fewer arguments than the superclass requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get(a) = a
        end
        class Memo < Base
          def self.get = super
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: wrong number of arguments (given 0, expected 1)") }
    end

    context "with a super that lacks a keyword that the superclass requires" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get(k:) = k
        end
        class Memo < Base
          def self.get
            super
          end
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:10: missing keyword: :k") }
    end

    context "with a method that a super calls and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Base
          def self.get = missing
        end
        class Memo < Base
          def self.get = super
        end
        Memo.get
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'missing' accepts this call") }
    end

    context "with a new of a class that has no initialize" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
        end
        Memo.new
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no definition of 'initialize' accepts this call") }
    end

    context "with a new that passes more arguments than initialize takes" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize = nil
        end
        Memo.new(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: wrong number of arguments (given 1, expected 0)") }
    end

    context "with an initialize that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize = missing
        end
        Memo.new
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'missing' accepts this call") }
    end

    context "with a yield in a method that a call passes no block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: no block given (yield)") }
    end

    context "with a block that a yield passes too few keywords" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one { |k:| k }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:5: missing keyword: :k") }
    end

    context "with a block that a yield passes fewer arguments than it takes and that calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def each_one = yield
        each_one do |a|
          missing
        end
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a block that no yield runs and an undefined method after it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def never(&block) = 1
        never { unknown }
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

    context "with a call of a lambda that takes more arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = lambda { |a| a }
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: wrong number of arguments (given 0, expected 1)") }
    end

    context "with a call of a Proc whose block calls an undefined method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = proc do
          missing
        end
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:12: no definition of 'missing' accepts this call") }
    end

    context "with a break in the block of a Proc" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        one = proc do
          break
        end
        one.call
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:12: break from proc-closure") }
    end

    context "with a Proc whose block is never called and an undefined method after it" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        one = proc { unknown }
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:9: no definition of 'missing' accepts this call") }
    end

    context "with a proc without a block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        proc
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a lambda without a block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        lambda
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a lambda that receives a block argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        def pass(&block) = lambda(&block)
        pass { 1 }
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: the lambda method requires a literal block") }
    end

    context "with a proc that receives nil as its block" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        proc(&nil)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:8: tried to create Proc object without a block") }
    end

    context "with a method that only calls itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = endless
        endless
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot determine the return type of 'endless'") }
    end

    context "with an operator on the value of a method that only calls itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = 1 + endless
        endless
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: cannot determine the return type of 'endless'") }
    end

    context "with a method that only calls itself and an undefined method after its call" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def endless = endless
        endless
        missing
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: no definition of 'missing' accepts this call") }
    end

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
          def copy(pin) = Primitive.new_instance((return pin))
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
          def self.stop(n) = super((return n; 0))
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

    context "with calls of native methods that do not take their receiver" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :next, function: :next, returns: Int, parameters: { self: Int }
          Primitive.native_def :zero, function: :zero, returns: Int, parameters: {}
          Primitive.native_def :pick, function: :pick, returns: Int, parameters: { other: Int }
        end
        a = 1
        b = a.zero
        c = a.next.zero
        d = a.next.pick(a.next)
        a.next.pick(b.next)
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
            int32_t b_3{};
            int32_t c_4{};
            int32_t d_5{};
            int32_t arg_6{};
            int32_t arg_7{};
            a_2 = 1;
            b_3 = ::BareRuby::Integer::zero();
            c_4 = (::BareRuby::Integer::next(a_2), ::BareRuby::Integer::zero());
            d_5 = (::BareRuby::Integer::next(a_2), arg_6 = ::BareRuby::Integer::next(a_2), \
        ::BareRuby::Integer::pick(arg_6));
            (::BareRuby::Integer::next(a_2), arg_7 = ::BareRuby::Integer::next(b_3), ::BareRuby::Integer::pick(arg_7));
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

    context "with ranges with both ends, without an end, with nil as an end and without a beginning" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          attr_reader :begin, :end
          def exclude_end? = @exclude_end
        end
        def first(range) = range.begin
        a = 1..2.5
        b = first(a)
        c = a.end
        d = (3...)
        e = d.exclude_end?
        f = (3..nil).begin
        g = (..4).end
        h = (i = 5; i)..6
        j = h.end
        k = d.end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Range_2;
        struct Range_3;
        struct Range_4;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          float end{};
          bool exclude_end{};
        };
        struct Range_2 {
          int32_t begin{};
          bool exclude_end{};
        };
        struct Range_3 {
          int32_t end{};
          bool exclude_end{};
        };
        struct Range_4 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t begin_5(::BareRuby::aot::Range_1*);
        int32_t begin_6(::BareRuby::aot::Range_2*);
        float end_7(::BareRuby::aot::Range_1*);
        int32_t end_8(::BareRuby::aot::Range_3*);
        int32_t end_9(::BareRuby::aot::Range_4*);
        void end_10(::BareRuby::aot::Range_2*);
        bool exclude_end_p_11(::BareRuby::aot::Range_2*);
        int32_t first_12(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*);
        int32_t begin_5(::BareRuby::aot::Range_1* self_13) {
          return self_13->begin;
        }
        int32_t begin_6(::BareRuby::aot::Range_2* self_14) {
          return self_14->begin;
        }
        float end_7(::BareRuby::aot::Range_1* self_15) {
          return self_15->end;
        }
        int32_t end_8(::BareRuby::aot::Range_3* self_16) {
          return self_16->end;
        }
        int32_t end_9(::BareRuby::aot::Range_4* self_17) {
          return self_17->end;
        }
        void end_10(::BareRuby::aot::Range_2* self_18) {
        }
        bool exclude_end_p_11(::BareRuby::aot::Range_2* self_19) {
          return self_19->exclude_end;
        }
        int32_t first_12(::BareRuby::aot::Object* self_20, ::BareRuby::aot::Range_1* range_21) {
          return ::BareRuby::aot::begin_5(range_21);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::aot::Range_1* a_23{};
            int32_t b_24{};
            float c_25{};
            ::BareRuby::aot::Range_2* d_26{};
            bool e_27{};
            int32_t f_28{};
            int32_t g_29{};
            ::BareRuby::aot::Range_4* h_30{};
            int32_t i_31{};
            int32_t j_32{};
            int32_t arg_38{};
            ::BareRuby::aot::Range_1 region_33{};
            ::BareRuby::aot::Range_2 region_34{};
            ::BareRuby::aot::Range_4 region_35{};
            a_23 = &(region_33 = ::BareRuby::aot::Range_1{1, 2.5f, false});
            b_24 = ::BareRuby::aot::first_12(self_22, a_23);
            c_25 = ::BareRuby::aot::end_7(a_23);
            d_26 = &(region_34 = ::BareRuby::aot::Range_2{3, true});
            e_27 = ::BareRuby::aot::exclude_end_p_11(d_26);
            ::BareRuby::aot::Range_2 region_36{};
            f_28 = ::BareRuby::aot::begin_6(&(region_36 = ::BareRuby::aot::Range_2{3, false}));
            ::BareRuby::aot::Range_3 region_37{};
            g_29 = ::BareRuby::aot::end_8(&(region_37 = ::BareRuby::aot::Range_3{4, false}));
            h_30 = ((i_31 = 5), arg_38 = i_31, &(region_35 = ::BareRuby::aot::Range_4{arg_38, 6, false}));
            j_32 = ::BareRuby::aot::end_9(h_30);
            ::BareRuby::aot::end_10(d_26);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with two ranges passed to one method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          attr_reader :end
        end
        def second(first, second) = second.end
        a = second(1..2, 3..4)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t end_2(::BareRuby::aot::Range_1*);
        int32_t second_3(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, ::BareRuby::aot::Range_1*);
        int32_t end_2(::BareRuby::aot::Range_1* self_4) {
          return self_4->end;
        }
        int32_t second_3(::BareRuby::aot::Object* self_5, ::BareRuby::aot::Range_1* first_6, ::BareRuby::aot::Range_1* second_7) {
          return ::BareRuby::aot::end_2(second_7);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            int32_t a_9{};
            ::BareRuby::aot::Range_1* arg_12{};
            ::BareRuby::aot::Range_1* arg_13{};
            ::BareRuby::aot::Range_1 region_10{};
            ::BareRuby::aot::Range_1 region_11{};
            a_9 = (arg_12 = &(region_10 = ::BareRuby::aot::Range_1{1, 2, false}), arg_13 = &(region_11 = ::BareRuby::aot::Range_1{3, 4, false}), ::BareRuby::aot::second_3(self_8, arg_12, arg_13));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an instance variable of a range that only an uncalled method assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def tag = @tag ? 1 : 2
          def store(v)
            @tag = v
          end
        end
        a = (1..2).tag
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t tag_2(::BareRuby::aot::Range_1*);
        int32_t tag_2(::BareRuby::aot::Range_1* self_3) {
          return 2;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int32_t a_5{};
            ::BareRuby::aot::Range_1 region_6{};
            a_5 = ::BareRuby::aot::tag_2(&(region_6 = ::BareRuby::aot::Range_1{1, 2, false}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a call that assigns an instance variable of a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def store(v) = @tag = v
        end
        (1..2.5).store(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: can't modify frozen Range") }
    end

    context "with a call that assigns the beginning of a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def move
            @begin = 5
          end
        end
        (1..2).move
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: can't modify frozen Range") }
    end

    context "with arrays of integers, instances, arrays, nil and nothing" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def length = Primitive.array_length
        end
        class Pin
          def initialize(number)
            @number = number
          end
        end
        a = [1, 2, 3]
        b = a.length
        c = [1, nil]
        d = []
        e = [nil, nil].length
        f = [[1.5], [2.5, 3.5]]
        g = [Pin.new(1), nil]
        h = [true, nil]
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
        int32_t length_3(::BareRuby::Array<int32_t>*);
        int32_t length_4(::BareRuby::Array<bool>*);
        int32_t initialize_5(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_6, int32_t forwarded_7) {
          *region_6 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_5(region_6, forwarded_7);
          return region_6;
        }
        int32_t length_3(::BareRuby::Array<int32_t>* self_8) {
          return self_8->length;
        }
        int32_t length_4(::BareRuby::Array<bool>* self_9) {
          return self_9->length;
        }
        int32_t initialize_5(::BareRuby::aot::Pin_1* self_10, int32_t number_11) {
          return (self_10->number = ::BareRuby::Nilable<int32_t>{true, number_11}).value;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            ::BareRuby::Array<int32_t>* a_13{};
            int32_t b_14{};
            ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* c_15{};
            ::BareRuby::Array<bool>* d_16{};
            int32_t e_17{};
            ::BareRuby::Array<::BareRuby::Array<float>*>* f_18{};
            ::BareRuby::Array<::BareRuby::aot::Pin_1*>* g_19{};
            ::BareRuby::Array<uint8_t>* h_20{};
            ::BareRuby::Array<float>* arg_31{};
            ::BareRuby::Array<float>* arg_32{};
            ::BareRuby::ArrayRegion<int32_t, 3> region_21{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_22{};
            ::BareRuby::ArrayRegion<bool, 0> region_23{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<float>*, 2> region_24{};
            ::BareRuby::ArrayRegion<float, 1> region_25{};
            ::BareRuby::ArrayRegion<float, 2> region_26{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Pin_1*, 2> region_27{};
            ::BareRuby::aot::Pin_1 region_28{};
            ::BareRuby::ArrayRegion<uint8_t, 2> region_29{};
            a_13 = region_21.assign({1, 2, 3});
            b_14 = ::BareRuby::aot::length_3(a_13);
            c_15 = region_22.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{}});
            d_16 = region_23.assign({});
            ::BareRuby::ArrayRegion<bool, 2> region_30{};
            e_17 = ::BareRuby::aot::length_4(region_30.assign({false, false}));
            f_18 = (arg_31 = region_25.assign({1.5f}), arg_32 = region_26.assign({2.5f, 3.5f}), region_24.assign({arg_31, arg_32}));
            g_19 = region_27.assign({::BareRuby::aot::new_2(&region_28, 1), nullptr});
            h_20 = region_29.assign({static_cast<uint8_t>(true), 2});
          }
        }
      CPP

      let(:array_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstdint>
        namespace BareRuby {
        template <typename T>
        struct Array {
          T* elements;
          int32_t length;
          template <typename Index>
          T* at(Index index) const {
            const auto position = index < 0 ? index + length : index;
            return position >= 0 && position < length ? elements + position : nullptr;
          }
        };
        template <typename T, int32_t Capacity>
        struct ArrayRegion {
          std::array<T, Capacity> elements;
          Array<T> array;
          Array<T>* assign(const std::array<T, Capacity>& values) {
            elements = values;
            array = {elements.data(), Capacity};
            return &array;
          }
        };
        }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp", "array.hpp") }
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("array.hpp")).to eq(array_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a native method of a class whose instance variables hold arrays and a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Led
          def initialize(pin)
            @pin = pin
          end
        end
        class Strip
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Strip }
          def initialize(leds, tags, rows, span)
            @leds = leds
            @tags = tags
            @rows = rows
            @span = span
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
        Strip.new([Led.new(5), nil], [Kit::Tag.new(8)], [[1, 2], [3, 4]], 1..9).show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Led_1;
        struct Range_2;
        struct Kit {
          struct Tag;
        };
        struct Strip {
          ::BareRuby::Array<::BareRuby::aot::Led_1*>* leds{};
          ::BareRuby::Array<::BareRuby::aot::Kit::Tag*>* tags{};
          ::BareRuby::Array<::BareRuby::Array<int32_t>*>* rows{};
          ::BareRuby::aot::Range_2* span{};
        };
        struct Kit::Tag {
          ::BareRuby::Nilable<int32_t> id{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Strip::show(BareRuby::aot::Strip* self) {
          std::printf("%d %d %d\\n", self->leds->length, self->tags->elements[0]->id.value, self->rows->elements[1]->elements[0]);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2 8 3\n") }
    end

    context "with an array and a range that a method two calls away keeps in the instance the program creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def length = Primitive.array_length
        end
        class Range
          attr_reader :end
        end
        class Strip
          def initialize = store
          def store
            @levels = [1, 2]
            @limits = 0..9
            nil
          end
          def size = @levels.length
          def last = @limits.end
        end
        strip = Strip.new
        a = strip.size
        b = strip.last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Strip_1;
        struct Range_2;
        struct Object {};
        struct Strip_1 {
          ::BareRuby::Array<int32_t>* levels{};
          ::BareRuby::aot::Range_2* limits{};
        };
        struct Range_2 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        int32_t length_4(::BareRuby::Array<int32_t>*);
        int32_t end_5(::BareRuby::aot::Range_2*);
        void initialize_6(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        void store_7(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        int32_t size_8(::BareRuby::aot::Strip_1*);
        int32_t last_9(::BareRuby::aot::Strip_1*);
        ::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1* region_10, ::BareRuby::ArrayRegion<int32_t, 2>* region_11, ::BareRuby::aot::Range_2* region_12) {
          *region_10 = ::BareRuby::aot::Strip_1{};
          ::BareRuby::aot::initialize_6(region_10, region_11, region_12);
          return region_10;
        }
        int32_t length_4(::BareRuby::Array<int32_t>* self_13) {
          return self_13->length;
        }
        int32_t end_5(::BareRuby::aot::Range_2* self_14) {
          return self_14->end;
        }
        void initialize_6(::BareRuby::aot::Strip_1* self_15, ::BareRuby::ArrayRegion<int32_t, 2>* region_16, ::BareRuby::aot::Range_2* region_17) {
          ::BareRuby::aot::store_7(self_15, region_16, region_17);
        }
        void store_7(::BareRuby::aot::Strip_1* self_18, ::BareRuby::ArrayRegion<int32_t, 2>* region_19, ::BareRuby::aot::Range_2* region_20) {
          self_18->levels = region_19->assign({1, 2});
          self_18->limits = &(*region_20 = ::BareRuby::aot::Range_2{0, 9, false});
        }
        int32_t size_8(::BareRuby::aot::Strip_1* self_21) {
          ::BareRuby::Array<int32_t>* arg_22{};
          return (arg_22 = self_21->levels, (arg_22 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::length_4(arg_22));
        }
        int32_t last_9(::BareRuby::aot::Strip_1* self_23) {
          ::BareRuby::aot::Range_2* arg_24{};
          return (arg_24 = self_23->limits, (arg_24 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::end_5(arg_24));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::aot::Strip_1* strip_26{};
            int32_t a_27{};
            int32_t b_28{};
            ::BareRuby::aot::Strip_1 region_29{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_30{};
            ::BareRuby::aot::Range_2 region_31{};
            strip_26 = ::BareRuby::aot::new_3(&region_29, &region_30, &region_31);
            a_27 = ::BareRuby::aot::size_8(strip_26);
            b_28 = ::BareRuby::aot::last_9(strip_26);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arrays and a range that methods create and return, once through a call of the method itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def length = Primitive.array_length
        end
        class Range
          attr_reader :end
        end
        def pair(n) = [n, 2]
        def span(n) = 1..n
        def last(done)
          return [7] if done
          last(true)
        end
        a = pair(3)
        b = pair(4)
        c = a.length
        d = b.length
        e = span(9).end
        f = last(false).length
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t length_2(::BareRuby::Array<int32_t>*);
        int32_t length_3(::BareRuby::Array<int32_t>*);
        int32_t end_4(::BareRuby::aot::Range_1*);
        ::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 2>*, int32_t);
        ::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, int32_t);
        ::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 1>*, bool);
        int32_t length_2(::BareRuby::Array<int32_t>* self_8) {
          return self_8->length;
        }
        int32_t length_3(::BareRuby::Array<int32_t>* self_9) {
          return self_9->length;
        }
        int32_t end_4(::BareRuby::aot::Range_1* self_10) {
          return self_10->end;
        }
        ::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object* self_11, ::BareRuby::ArrayRegion<int32_t, 2>* region_12, int32_t n_13) {
          return region_12->assign({n_13, 2});
        }
        ::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object* self_14, ::BareRuby::aot::Range_1* region_15, int32_t n_16) {
          return &(*region_15 = ::BareRuby::aot::Range_1{1, n_16, false});
        }
        ::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object* self_17, ::BareRuby::ArrayRegion<int32_t, 1>* region_18, bool done_19) {
          if (done_19) {
            return region_18->assign({7});
          }
          return ::BareRuby::aot::last_7(self_17, region_18, true);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            ::BareRuby::Array<int32_t>* a_21{};
            ::BareRuby::Array<int32_t>* b_22{};
            int32_t c_23{};
            int32_t d_24{};
            int32_t e_25{};
            int32_t f_26{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_27{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_28{};
            a_21 = ::BareRuby::aot::pair_5(self_20, &region_27, 3);
            b_22 = ::BareRuby::aot::pair_5(self_20, &region_28, 4);
            c_23 = ::BareRuby::aot::length_2(a_21);
            d_24 = ::BareRuby::aot::length_2(b_22);
            ::BareRuby::aot::Range_1 region_29{};
            e_25 = ::BareRuby::aot::end_4(::BareRuby::aot::span_6(self_20, &region_29, 9));
            ::BareRuby::ArrayRegion<int32_t, 1> region_30{};
            f_26 = ::BareRuby::aot::length_3(::BareRuby::aot::last_7(self_20, &region_30, false));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of the elements of arrays" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        a = [1, 2]
        b = a[-1]
        c = [2.5, nil][0]
        d = [true][5]
        e = [[1], nil][0]
        f = [nil][0]
        g = [][0]
        h = [Object][0]
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>*, int32_t);
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
        uint8_t aref_3(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t);
        void aref_5(::BareRuby::Array<bool>*, int32_t);
        void aref_6(::BareRuby::Array<bool>*, int32_t);
        bool aref_7(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>* self_8, int32_t index_9) {
          int32_t* element_10{};
          return (element_10 = self_8->at(index_9), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{});
        }
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_11, int32_t index_12) {
          ::BareRuby::Nilable<float>* element_13{};
          return (element_13 = self_11->at(index_12), element_13 != nullptr ? *element_13 : ::BareRuby::Nilable<float>{});
        }
        uint8_t aref_3(::BareRuby::Array<bool>* self_14, int32_t index_15) {
          bool* element_16{};
          return (element_16 = self_14->at(index_15), element_16 != nullptr ? static_cast<uint8_t>(*element_16) : 2);
        }
        ::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_17, int32_t index_18) {
          ::BareRuby::Array<int32_t>** element_19{};
          return (element_19 = self_17->at(index_18), element_19 != nullptr ? *element_19 : nullptr);
        }
        void aref_5(::BareRuby::Array<bool>* self_20, int32_t index_21) {
          static_cast<void>(self_20->at(index_21));
        }
        void aref_6(::BareRuby::Array<bool>* self_22, int32_t index_23) {
          static_cast<void>(self_22->at(index_23));
        }
        bool aref_7(::BareRuby::Array<bool>* self_24, int32_t index_25) {
          return self_24->at(index_25) != nullptr;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_26{&main_object};
            ::BareRuby::Array<int32_t>* a_27{};
            ::BareRuby::Nilable<int32_t> b_28{};
            ::BareRuby::Nilable<float> c_29{};
            uint8_t d_30{2};
            ::BareRuby::Array<int32_t>* e_31{};
            bool h_32{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_33{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_34{};
            ::BareRuby::ArrayRegion<int32_t, 1> region_35{};
            ::BareRuby::ArrayRegion<bool, 1> region_36{};
            a_27 = region_33.assign({1, 2});
            b_28 = ::BareRuby::aot::aref_1(a_27, -1);
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_37{};
            c_29 = ::BareRuby::aot::aref_2(region_37.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}}), 0);
            ::BareRuby::ArrayRegion<bool, 1> region_38{};
            d_30 = ::BareRuby::aot::aref_3(region_38.assign({true}), 5);
            e_31 = ::BareRuby::aot::aref_4(region_34.assign({region_35.assign({1}), nullptr}), 0);
            ::BareRuby::ArrayRegion<bool, 1> region_39{};
            ::BareRuby::aot::aref_5(region_39.assign({false}), 0);
            ::BareRuby::ArrayRegion<bool, 0> region_40{};
            ::BareRuby::aot::aref_6(region_40.assign({}), 0);
            h_32 = ::BareRuby::aot::aref_7(region_36.assign({false}), 0);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to the elements of arrays" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1, 2]
        a[-1] = 5
        b = (a[3_000_000_000] = 6)
        c = [2.5, nil]
        c[0] = nil
        c[1] = 3.5
        d = [nil]
        d[0] = nil
        e = [a, nil]
        e[1] = a
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t aset_1(::BareRuby::Array<int32_t>*, int64_t, int32_t);
        void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
        float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t, float);
        void aset_4(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t, ::BareRuby::Array<int32_t>*);
        int32_t aset_1(::BareRuby::Array<int32_t>* self_6, int64_t index_7, int32_t value_8) {
          int64_t arg_9{};
          int32_t arg_10{};
          int32_t* element_11{};
          return (arg_9 = index_7, arg_10 = value_8, element_11 = self_6->at(arg_9), (element_11 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_11 = arg_10, arg_10);
        }
        void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_12, int32_t index_13) {
          int32_t arg_14{};
          ::BareRuby::Nilable<float>* element_15{};
          (arg_14 = index_13, element_15 = self_12->at(arg_14), (element_15 != nullptr ? static_cast<void>(0) : \
        std::terminate()), *element_15 = ::BareRuby::Nilable<float>{}, static_cast<void>(0));
        }
        float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>* self_16, int32_t index_17, float value_18) {
          int32_t arg_19{};
          float arg_20{};
          ::BareRuby::Nilable<float>* element_21{};
          return (arg_19 = index_17, arg_20 = value_18, element_21 = self_16->at(arg_19), (element_21 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_21 = ::BareRuby::Nilable<float>{true, arg_20}, arg_20);
        }
        void aset_4(::BareRuby::Array<bool>* self_22, int32_t index_23) {
          int32_t arg_24{};
          bool* element_25{};
          (arg_24 = index_23, element_25 = self_22->at(arg_24), (element_25 != nullptr ? static_cast<void>(0) : \
        std::terminate()), *element_25 = false, static_cast<void>(0));
        }
        ::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_26, int32_t index_27, \
        ::BareRuby::Array<int32_t>* value_28) {
          int32_t arg_29{};
          ::BareRuby::Array<int32_t>* arg_30{};
          ::BareRuby::Array<int32_t>** element_31{};
          return (arg_29 = index_27, arg_30 = value_28, element_31 = self_26->at(arg_29), (element_31 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_31 = arg_30, arg_30);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_32{&main_object};
            ::BareRuby::Array<int32_t>* a_33{};
            int32_t b_34{};
            ::BareRuby::Array<::BareRuby::Nilable<float>>* c_35{};
            ::BareRuby::Array<bool>* d_36{};
            ::BareRuby::Array<::BareRuby::Array<int32_t>*>* e_37{};
            ::BareRuby::Array<::BareRuby::Array<int32_t>*>* arg_42{};
            ::BareRuby::Array<int32_t>* arg_43{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_38{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_39{};
            ::BareRuby::ArrayRegion<bool, 1> region_40{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_41{};
            a_33 = region_38.assign({1, 2});
            ::BareRuby::aot::aset_1(a_33, static_cast<int64_t>(-1), 5);
            b_34 = (::BareRuby::aot::aset_1(a_33, 3000000000, 6), 6);
            c_35 = region_39.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}});
            ::BareRuby::aot::aset_2(c_35, 0);
            ::BareRuby::aot::aset_3(c_35, 1, 3.5f);
            d_36 = region_40.assign({false});
            ::BareRuby::aot::aset_4(d_36, 0);
            e_37 = region_41.assign({a_33, nullptr});
            (arg_42 = e_37, arg_43 = a_33, ::BareRuby::aot::aset_5(arg_42, 1, arg_43));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a Float and a value that may be nil as the index of an array" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        a = [[1], [2]][1.5]
        b = [0.5][0]
        c = [true][b]
      RUBY

      let(:expected_functions) { <<~CPP }
        ::BareRuby::Array<int32_t>* aref_1(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_4, float index_5) {
          ::BareRuby::Array<int32_t>** element_6{};
          return (element_6 = self_4->at(static_cast<int32_t>(index_5)), element_6 != nullptr ? *element_6 : nullptr);
        }
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<float>* self_7, int32_t index_8) {
          float* element_9{};
          return (element_9 = self_7->at(index_8), element_9 != nullptr ? ::BareRuby::Nilable<float>{true, *element_9} : ::BareRuby::Nilable<float>{});
        }
        uint8_t aref_3(::BareRuby::Array<bool>* self_10, ::BareRuby::Nilable<float> index_11) {
          ::BareRuby::Nilable<float> arg_12{};
          bool* element_13{};
          return (arg_12 = index_11, (arg_12.present ? static_cast<void>(0) : std::terminate()), (element_13 = self_10->at(static_cast<int32_t>(arg_12.value)), element_13 != nullptr ? static_cast<uint8_t>(*element_13) : 2));
        }
      CPP

      it { expect(files.fetch("main.cpp")).to include(expected_functions) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods whose names are operators" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          def initialize = nil
          def [](a) = 1
          def []=(a, b)
            2
          end
          def ==(a) = 3
          def ===(a) = 4
          def !=(a) = 5
          def ! = 6
          def =~(a) = 7
          def !~(a) = 8
          def <=>(a) = 9
          def <(a) = 10
          def <=(a) = 11
          def >(a) = 12
          def >=(a) = 13
          def +(a) = 14
          def -(a) = 15
          def *(a) = 16
          def /(a) = 17
          def %(a) = 18
          def **(a) = 19
          def <<(a) = 20
          def >>(a) = 21
          def &(a) = 22
          def |(a) = 23
          def ^(a) = 24
          def ~ = 25
          def +@ = 26
          def -@ = 27
        end
        a = Pin.new
        b = a[1]
        a[1] = 2
        c = a == 1
        d = a === 1
        e = a != 1
        f = !a
        g = a =~ 1
        h = a !~ 1
        i = a <=> 1
        j = a < 1
        k = a <= 1
        l = a > 1
        m = a >= 1
        n = a + 1
        o = a - 1
        p = a * 1
        q = a / 1
        r = a % 1
        s = a**1
        t = a << 1
        u = a >> 1
        v = a & 1
        w = a | 1
        x = a ^ 1
        y = ~a
        z = +a
        aa = -a
      RUBY

      let(:function_names) { files.fetch("main.cpp").scan(/^int32_t (\w+)_\d+\(.*\);$/).flatten }

      let(:expected_names) { <<~NAMES.split }
        aref aset eq eqq not_equal not match not_match cmp lt le gt ge plus minus mul div modulo pow lshift rshift
        and or xor comp uplus uminus
      NAMES

      it { expect(function_names).to eq(expected_names) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read of an array at nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1][nil]
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no implicit conversion from nil to integer") }
    end

    context "with an assignment to an element of an array at nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def set(value) = Primitive.array_store(nil, value)
        end
        [1].set(2)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no implicit conversion from nil to integer") }
    end

    context "with a read of an array at nil that never runs" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        def pick(list)
          return 1
          list[nil]
        end
        a = pick([1])
      RUBY

      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an array of elements that a method of an array reads" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def length = Primitive.array_length
          def ends = [Primitive.array_element(0), Primitive.array_element(-1), length].length
        end
        a = [1, 2].ends
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t length_1(::BareRuby::Array<int32_t>*);
        int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*);
        int32_t ends_3(::BareRuby::Array<int32_t>*);
        int32_t length_1(::BareRuby::Array<int32_t>* self_4) {
          return self_4->length;
        }
        int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5) {
          return self_5->length;
        }
        int32_t ends_3(::BareRuby::Array<int32_t>* self_6) {
          int32_t* element_8{};
          ::BareRuby::Nilable<int32_t> arg_9{};
          int32_t* element_10{};
          ::BareRuby::Nilable<int32_t> arg_11{};
          ::BareRuby::Nilable<int32_t> arg_12{};
          ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_7{};
          return ::BareRuby::aot::length_2((arg_9 = (element_8 = self_6->at(0), element_8 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_8} : ::BareRuby::Nilable<int32_t>{}), arg_11 = (element_10 = self_6->at(-1), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{}), arg_12 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::length_1(self_6)}, region_7.assign({arg_9, arg_11, arg_12})));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            int32_t a_14{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_15{};
            a_14 = ::BareRuby::aot::ends_3(region_15.assign({1, 2}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with array elements and range ends that return" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          attr_reader :end
        end
        def pick(n, c)
          list = [n, (c ? (return 7) : 8), n]
          list[1]
        end
        def last(n, c)
          range = n..(return 5 if c; 4)
          range.end
        end
        def never(n)
          [n, (return 6; n), n]
          0
        end
        a = pick(1, true)
        b = pick(1, false)
        c = last(1, true)
        d = last(1, false)
        e = never(1)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>*, int32_t);
        int32_t end_3(::BareRuby::aot::Range_1*);
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, int32_t, bool);
        int32_t last_5(::BareRuby::aot::Object*, int32_t, bool);
        int32_t never_6(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>* self_7, int32_t index_8) {
          int32_t* element_9{};
          return (element_9 = self_7->at(index_8), element_9 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_9} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t end_3(::BareRuby::aot::Range_1* self_10) {
          return self_10->end;
        }
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_11, int32_t n_12, bool c_13) {
          ::BareRuby::Array<int32_t>* list_14{};
          int32_t arg_16{};
          int32_t arg_17{};
          ::BareRuby::ArrayRegion<int32_t, 3> region_15{};
          arg_16 = n_12;
          {
            if (c_13) {
              return ::BareRuby::Nilable<int32_t>{true, 7};
            } else {
              arg_17 = 8;
            }
          }
          list_14 = region_15.assign({arg_16, arg_17, n_12});
          return ::BareRuby::aot::aref_2(list_14, 1);
        }
        int32_t last_5(::BareRuby::aot::Object* self_18, int32_t n_19, bool c_20) {
          ::BareRuby::aot::Range_1* range_21{};
          int32_t arg_23{};
          ::BareRuby::aot::Range_1 region_22{};
          arg_23 = n_19;
          if (c_20) {
            return 5;
          }
          range_21 = &(region_22 = ::BareRuby::aot::Range_1{arg_23, 4, false});
          return ::BareRuby::aot::end_3(range_21);
        }
        int32_t never_6(::BareRuby::aot::Object* self_24, int32_t n_25) {
          ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_26{};
          {
            return 6;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_27{&main_object};
            ::BareRuby::Nilable<int32_t> a_28{};
            ::BareRuby::Nilable<int32_t> b_29{};
            int32_t c_30{};
            int32_t d_31{};
            int32_t e_32{};
            a_28 = ::BareRuby::aot::pick_4(self_27, 1, true);
            b_29 = ::BareRuby::aot::pick_4(self_27, 1, false);
            c_30 = ::BareRuby::aot::last_5(self_27, 1, true);
            d_31 = ::BareRuby::aot::last_5(self_27, 1, false);
            e_32 = ::BareRuby::aot::never_6(self_27, 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an array and a range that a loop creates again from the ones before them" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          attr_reader :begin, :end
        end
        list = [1, 2]
        range = 1..2
        i = true
        while i
          list = [list[1], list[0]]
          range = range.end..range.begin
          i = false
        end
        a = list[0]
        b = range.begin
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*, int32_t);
        int32_t begin_3(::BareRuby::aot::Range_1*);
        int32_t end_4(::BareRuby::aot::Range_1*);
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5, int32_t index_6) {
          ::BareRuby::Nilable<int32_t>* element_7{};
          return (element_7 = self_5->at(index_6), element_7 != nullptr ? *element_7 : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t begin_3(::BareRuby::aot::Range_1* self_8) {
          return self_8->begin;
        }
        int32_t end_4(::BareRuby::aot::Range_1* self_9) {
          return self_9->end;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* list_11{};
            ::BareRuby::aot::Range_1* range_12{};
            bool i_13{};
            ::BareRuby::Nilable<int32_t> a_14{};
            int32_t b_15{};
            ::BareRuby::Nilable<int32_t> arg_20{};
            ::BareRuby::Nilable<int32_t> arg_21{};
            int32_t arg_22{};
            int32_t arg_23{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_16{};
            ::BareRuby::aot::Range_1 region_17{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_18{};
            ::BareRuby::aot::Range_1 region_19{};
            list_11 = region_16.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{true, 2}});
            range_12 = &(region_17 = ::BareRuby::aot::Range_1{1, 2, false});
            i_13 = true;
            while (i_13) {
              list_11 = (arg_20 = ::BareRuby::aot::aref_2(list_11, 1), arg_21 = ::BareRuby::aot::aref_2(list_11, 0), region_18.assign({arg_20, arg_21}));
              range_12 = (arg_22 = ::BareRuby::aot::end_4(range_12), arg_23 = ::BareRuby::aot::begin_3(range_12), &(region_19 = ::BareRuby::aot::Range_1{arg_22, arg_23, false}));
              i_13 = false;
            }
            a_14 = ::BareRuby::aot::aref_2(list_11, 0);
            b_15 = ::BareRuby::aot::begin_3(range_12);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with indexes of an array and a beginning of a range that never have a value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def first = Primitive.array_element((return 1; 0))
          def fill = Primitive.array_store((return 2; 0), 3)
        end
        class Object
          def ends(n)
            (return n; n)..n
            0
          end
        end
        a = [5].first
        b = [5].fill
        c = ends(6)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> first_2(::BareRuby::Array<int32_t>*);
        int32_t fill_3(::BareRuby::Array<int32_t>*);
        int32_t ends_4(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> first_2(::BareRuby::Array<int32_t>* self_5) {
          {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          }
        }
        int32_t fill_3(::BareRuby::Array<int32_t>* self_6) {
          {
            return 2;
          }
        }
        int32_t ends_4(::BareRuby::aot::Object* self_7, int32_t n_8) {
          ::BareRuby::aot::Range_1 region_9{};
          return n_8;
        }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to include(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read of the size of a pointer" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pointer_size = Primitive.pointer_size
        a = pointer_size
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t pointer_size_1(::BareRuby::aot::Object*);
        int32_t pointer_size_1(::BareRuby::aot::Object* self_2) {
          return static_cast<int32_t>(sizeof(void*));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_3{&main_object};
            int32_t a_4{};
            a_4 = ::BareRuby::aot::pointer_size_1(self_3);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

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

    context "with an exception that nothing takes" do
      let(:source) { <<~RUBY }
        class BasicObject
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
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_2{&main_object};
              ::BareRuby::aot::Boom_1* region_3 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              ::BareRuby::Object::show(1);
              if (::BareRuby::handled != nullptr) std::terminate();
              throw region_3;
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
        2 48
        3 48
        4 56
        5 56
        6 56
        7 0
        8 24
        8 48
        9 48
        10 48
        11 32
        12 32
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

    context "with symbols whose names a native method reads" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
          Primitive.native_def :picked, function: :picked, returns: Symbol, parameters: { symbol: Symbol }
        end
        def pick(first) = first ? :ready : :"\"a\\\n\0001é"
        kept = :ready
        show(kept)
        show(pick(true))
        show(pick(false))
        show(picked(:[]=))
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"ready", 5},
          {"\042a\134\012\0001\303\251", 8},
          {"[]=", 3},
        };

        namespace BareRuby::aot {
        struct Object {};
        uint32_t pick_1(::BareRuby::aot::Object*, bool);
        uint32_t pick_1(::BareRuby::aot::Object* self_2, bool first_3) {
          if (first_3) {
            return 1u;
          } else {
            return 2u;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            uint32_t kept_5{};
            kept_5 = 1u;
            ::BareRuby::Object::show(kept_5);
            ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, true));
            ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, false));
            ::BareRuby::Object::show(::BareRuby::Object::picked(3u));
          }
        }
      CPP

      let(:expected_table) { <<~CPP }
        #pragma once
        #include <cstdint>
        namespace BareRuby {
        struct SymbolName {
          const char* bytes;
          uint32_t length;
        };
        extern const SymbolName symbol_names[];
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(uint32_t symbol) {
          const BareRuby::SymbolName& name = BareRuby::symbol_names[symbol];
          std::printf("%u", symbol);
          for (uint32_t index = 0; index < name.length; index++) {
            std::printf(" %d", static_cast<unsigned char>(name.bytes[index]));
          }
          std::printf("\\n");
        }
        uint32_t BareRuby::Object::picked(uint32_t symbol) { return symbol; }
      CPP

      let(:expected_output) { <<~TEXT }
        1 114 101 97 100 121
        1 114 101 97 100 121
        2 34 97 92 10 0 49 195 169
        3 91 93 61
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("symbol_table.hpp")).to eq(expected_table) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a native method that takes a symbol in a program without symbols" do
      let(:source) { <<~RUBY }
        class Symbol
          Primitive.native_def :==, function: :eq_ovl_symbol, returns: Bool, parameters: { self: Symbol, other: Symbol }
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
        };

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with symbols that may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Memo
          def initialize(mode)
            @mode = mode if mode
          end
          def mode = @mode
        end
        def low(wanted) = (:low if wanted)
        def mode_of(symbol) = Memo.new(symbol).mode || :none
        show(low(true) || :high)
        show(low(false) || :high)
        show(mode_of(:on))
        show(mode_of(nil))
        list = [:first, nil]
        show(list[0] || :none)
        show(list[1] || :none)
        last = nil
        last ||= :last
        show(last)
        last = nil
        last ||= low(true)
        show(last) if last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"low", 3},
          {"none", 4},
          {"high", 4},
          {"on", 2},
          {"first", 5},
          {"last", 4},
        };

        namespace BareRuby::aot {
        struct Memo_1;
        struct Object {};
        struct Memo_1 {
          uint32_t mode{};
        };
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, uint32_t);
        ::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1*);
        uint32_t aref_4(::BareRuby::Array<uint32_t>*, int32_t);
        uint32_t initialize_5(::BareRuby::aot::Memo_1*, uint32_t);
        void initialize_6(::BareRuby::aot::Memo_1*);
        uint32_t mode_7(::BareRuby::aot::Memo_1*);
        uint32_t low_8(::BareRuby::aot::Object*, bool);
        uint32_t mode_of_9(::BareRuby::aot::Object*, uint32_t);
        uint32_t mode_of_10(::BareRuby::aot::Object*);
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_11, uint32_t forwarded_12) {
          *region_11 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_5(region_11, forwarded_12);
          return region_11;
        }
        ::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1* region_13) {
          *region_13 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_6(region_13);
          return region_13;
        }
        uint32_t aref_4(::BareRuby::Array<uint32_t>* self_14, int32_t index_15) {
          uint32_t* element_16{};
          return (element_16 = self_14->at(index_15), element_16 != nullptr ? *element_16 : uint32_t{});
        }
        uint32_t initialize_5(::BareRuby::aot::Memo_1* self_17, uint32_t mode_18) {
          return (self_17->mode = mode_18);
        }
        void initialize_6(::BareRuby::aot::Memo_1* self_19) {
        }
        uint32_t mode_7(::BareRuby::aot::Memo_1* self_20) {
          return self_20->mode;
        }
        uint32_t low_8(::BareRuby::aot::Object* self_21, bool wanted_22) {
          if (wanted_22) {
            return 1u;
          } else {
            return uint32_t{};
          }
        }
        uint32_t mode_of_9(::BareRuby::aot::Object* self_23, uint32_t symbol_24) {
          ::BareRuby::aot::Memo_1 region_25{};
          uint32_t left_26{};
          if ((left_26 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_2(&region_25, symbol_24))) != 0) {
            return left_26;
          } else {
            return 2u;
          }
        }
        uint32_t mode_of_10(::BareRuby::aot::Object* self_27) {
          ::BareRuby::aot::Memo_1 region_28{};
          uint32_t left_29{};
          if ((left_29 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_3(&region_28))) != 0) {
            return left_29;
          } else {
            return 2u;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_30{&main_object};
            ::BareRuby::Array<uint32_t>* list_31{};
            uint32_t last_32{};
            uint32_t left_34{};
            uint32_t left_35{};
            uint32_t left_36{};
            uint32_t left_37{};
            uint32_t arg_38{};
            uint32_t arg_39{};
            ::BareRuby::ArrayRegion<uint32_t, 2> region_33{};
            ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::low_8(self_30, true)) != 0 ? left_34 : 3u));
            ::BareRuby::Object::show(((left_35 = ::BareRuby::aot::low_8(self_30, false)) != 0 ? left_35 : 3u));
            ::BareRuby::Object::show(::BareRuby::aot::mode_of_9(self_30, 4u));
            ::BareRuby::Object::show(::BareRuby::aot::mode_of_10(self_30));
            list_31 = region_33.assign({5u, uint32_t{}});
            ::BareRuby::Object::show(((left_36 = ::BareRuby::aot::aref_4(list_31, 0)) != 0 ? left_36 : 2u));
            ::BareRuby::Object::show(((left_37 = ::BareRuby::aot::aref_4(list_31, 1)) != 0 ? left_37 : 2u));
            last_32 = uint32_t{};
            last_32 = 6u;
            (arg_38 = last_32, (arg_38 != 0 ? static_cast<void>(::BareRuby::Object::show(arg_38)) : std::terminate()));
            last_32 = uint32_t{};
            last_32 = ::BareRuby::aot::low_8(self_30, true);
            if (last_32 != 0) {
              (arg_39 = last_32, (arg_39 != 0 ? static_cast<void>(::BareRuby::Object::show(arg_39)) : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(uint32_t symbol) { std::puts(BareRuby::symbol_names[symbol].bytes); }
      CPP

      let(:expected_output) { <<~TEXT }
        low
        high
        on
        none
        first
        none
        last
        low
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with string literals" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :same?, function: :same_p, returns: Bool, parameters: { left: String, right: String }
          Primitive.native_def :echo, function: :echo, returns: String, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize(text)
            @text = text if text
          end
          def text = @text
        end
        def fixed = "fixed"
        def pick(wanted) = (fixed if wanted)
        show("q\"\\\0\n1é")
        show("")
        show(echo("back"))
        show(pick(true) || "none")
        show(pick(false) || "none")
        show(Memo.new("kept").text || "none")
        def tag(_value) = "tag"
        show("same") if same?(tag(1), tag(1.5))
        show("other") unless same?("fixed", "fixed")
        "unused"
        show("last") if "always"
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_15{"fixed", 5};
        const ::BareRuby::String string_20{"tag", 3};
        const ::BareRuby::String string_25{"q\042\134\000\0121\303\251", 8};
        const ::BareRuby::String string_26{"", 0};
        const ::BareRuby::String string_27{"back", 4};
        const ::BareRuby::String string_28{"none", 4};
        const ::BareRuby::String string_30{"none", 4};
        const ::BareRuby::String string_32{"none", 4};
        const ::BareRuby::String string_33{"kept", 4};
        const ::BareRuby::String string_37{"same", 4};
        const ::BareRuby::String string_38{"fixed", 5};
        const ::BareRuby::String string_39{"fixed", 5};
        const ::BareRuby::String string_40{"other", 5};
        const ::BareRuby::String string_41{"unused", 6};
        const ::BareRuby::String string_42{"last", 4};
        }

        namespace BareRuby::aot {
        struct Memo_1;
        struct Object {};
        struct Memo_1 {
          ::BareRuby::String* text{};
        };
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
        ::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
        ::BareRuby::String* text_4(::BareRuby::aot::Memo_1*);
        ::BareRuby::String* fixed_5(::BareRuby::aot::Object*);
        ::BareRuby::String* pick_6(::BareRuby::aot::Object*, bool);
        ::BareRuby::String* tag_7(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::String* tag_8(::BareRuby::aot::Object*, float);
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_9, ::BareRuby::String* forwarded_10) {
          *region_9 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_3(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1* self_11, ::BareRuby::String* text_12) {
          return (self_11->text = text_12);
        }
        ::BareRuby::String* text_4(::BareRuby::aot::Memo_1* self_13) {
          return self_13->text;
        }
        ::BareRuby::String* fixed_5(::BareRuby::aot::Object* self_14) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_15);
        }
        ::BareRuby::String* pick_6(::BareRuby::aot::Object* self_16, bool wanted_17) {
          if (wanted_17) {
            return ::BareRuby::aot::fixed_5(self_16);
          } else {
            return nullptr;
          }
        }
        ::BareRuby::String* tag_7(::BareRuby::aot::Object* self_18, int32_t _value_19) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        ::BareRuby::String* tag_8(::BareRuby::aot::Object* self_21, float _value_22) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_23{&main_object};
            ::BareRuby::String* left_29{};
            ::BareRuby::String* left_31{};
            ::BareRuby::String* left_34{};
            ::BareRuby::String* arg_35{};
            ::BareRuby::String* arg_36{};
            ::BareRuby::aot::Memo_1 region_24{};
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_25));
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
            ::BareRuby::Object::show(::BareRuby::Object::echo(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27)));
            ::BareRuby::Object::show(((left_29 = ::BareRuby::aot::pick_6(self_23, true)) != nullptr ? left_29 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_28)));
            ::BareRuby::Object::show(((left_31 = ::BareRuby::aot::pick_6(self_23, false)) != nullptr ? left_31 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_30)));
            ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::text_4(::BareRuby::aot::new_2(&region_24, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_33)))) != nullptr ? left_34 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32)));
            if ((arg_35 = ::BareRuby::aot::tag_7(self_23, 1), arg_36 = ::BareRuby::aot::tag_8(self_23, 1.5f), ::BareRuby::Object::same_p(arg_35, arg_36))) {
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_37));
            }
            if (::BareRuby::Object::same_p(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_38), const_cast<::BareRuby::String*>(&::BareRuby::aot::string_39))) {
            } else {
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
            }
            const_cast<::BareRuby::String*>(&::BareRuby::aot::string_41);
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_42));
          }
        }
      CPP

      let(:string_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstddef>
        #include <cstdint>
        #include <cstring>
        namespace BareRuby {
        struct String {
          const char* bytes;
          int32_t length;
        };
        template <std::size_t Count>
        std::size_t joined_length(const std::array<const String*, Count>& parts) {
          std::size_t length = 0;
          for (const String* part : parts) length += part->length;
          return length;
        }
        template <std::size_t Count>
        String join(const std::array<const String*, Count>& parts, void* region) {
          char* bytes = static_cast<char*>(region);
          int32_t length = 0;
          for (const String* part : parts) {
            std::memcpy(bytes + length, part->bytes, part->length);
            length += part->length;
          }
          return {bytes, length};
        }
        template <std::size_t NameLength>
        struct NamedText {
          std::array<char, NameLength + 2 * sizeof(void*) + 6> bytes;
          String string;
          template <typename T>
          String* write(const char* name, T object) {
            std::uintptr_t digits = 0;
            std::memcpy(&digits, &object, sizeof object < sizeof digits ? sizeof object : sizeof digits);
            std::memcpy(&bytes[0], "#<", 2);
            std::memcpy(&bytes[2], name, NameLength);
            std::memcpy(&bytes[NameLength + 2], ":0x", 3);
            for (std::size_t index = bytes.size() - 2; index > NameLength + 4; index--, digits /= 16) {
              bytes[index] = "0123456789abcdef"[digits % 16];
            }
            bytes.back() = '>';
            string = {bytes.data(), static_cast<int32_t>(bytes.size())};
            return &string;
          }
        };
        }
      CPP

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"

        namespace BareRuby::Object {
        void show(::BareRuby::String*);
        bool same_p(::BareRuby::String*, ::BareRuby::String*);
        ::BareRuby::String* echo(::BareRuby::String*);
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%d", text->length);
          for (int32_t index = 0; index < text->length; index++) {
            std::printf(" %d", static_cast<unsigned char>(text->bytes[index]));
          }
          std::printf("\\n");
        }
        bool BareRuby::Object::same_p(BareRuby::String* left, BareRuby::String* right) { return left == right; }
        BareRuby::String* BareRuby::Object::echo(BareRuby::String* text) { return text; }
      CPP

      let(:expected_output) { <<~TEXT }
        8 113 34 92 0 10 49 195 169
        0
        4 98 97 99 107
        5 102 105 120 101 100
        4 110 111 110 101
        4 107 101 112 116
        4 115 97 109 101
        5 111 116 104 101 114
        4 108 97 115 116
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("string.hpp")).to eq(string_text) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an instance variable that holds a string and that a native method reads" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Label
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Label }
          def initialize(text, kind)
            @text = text
            @kind = kind
          end
        end
        Label.new("port", :input).show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"

        namespace BareRuby::aot {
        struct Label {
          ::BareRuby::String* text{};
          uint32_t kind{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Label::show(BareRuby::aot::Label* self) {
          std::printf("%s %s\\n", self->text->bytes, BareRuby::symbol_names[self->kind].bytes);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("port input\n") }
    end

    context "with interpolated strings whose parts have effects" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Integer
          Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
          Primitive.native_def :==, function: :eq, returns: Bool, parameters: { self: Int, other: Int }
        end
        class NilClass
          def to_s = ""
        end
        def step(text)
          show(text)
          text
        end
        def leave(number)
          show("#{step("c")}#{return if number == 1; number}#{step("d")}")
        end
        a = 1
        show("<#{a}#{a = 2; a}\n#{a}>")
        show("#{step("a")}-#{"#{step("b")}#{a}"}")
        leave(1)
        leave(2)
        b = nil
        b = 3 if a == 1
        show("[#{b}#{}#{"é"}]")
        "#{step("e")}"
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_4{"", 0};
        const ::BareRuby::String string_12{"c", 1};
        const ::BareRuby::String string_16{"d", 1};
        const ::BareRuby::String string_27{"<", 1};
        const ::BareRuby::String string_32{"\012", 1};
        const ::BareRuby::String string_35{">", 1};
        const ::BareRuby::String string_40{"a", 1};
        const ::BareRuby::String string_41{"-", 1};
        const ::BareRuby::String string_44{"b", 1};
        const ::BareRuby::String string_53{"[", 1};
        const ::BareRuby::String string_58{"\303\251", 2};
        const ::BareRuby::String string_59{"]", 1};
        const ::BareRuby::String string_63{"e", 1};
        }

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::String* to_s_1();
        ::BareRuby::String* step_2(::BareRuby::aot::Object*, ::BareRuby::String*);
        void leave_3(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::String* to_s_1() {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_4);
        }
        ::BareRuby::String* step_2(::BareRuby::aot::Object* self_5, ::BareRuby::String* text_6) {
          ::BareRuby::Object::show(text_6);
          return text_6;
        }
        void leave_3(::BareRuby::aot::Object* self_7, int32_t number_8) {
          ::BareRuby::String* arg_10{};
          ::BareRuby::String* value_11{};
          int32_t value_13{};
          ::BareRuby::String* text_14{};
          ::BareRuby::String* value_15{};
          std::array<const ::BareRuby::String*, 3> parts_17{};
          void* bytes_18{};
          ::BareRuby::String region_9{};
          value_11 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_12));
          if (::BareRuby::Integer::eq(number_8, 1)) {
            return;
          }
          value_13 = number_8;
          text_14 = ::BareRuby::Integer::digit(value_13);
          value_15 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_16));
          parts_17 = {value_11, text_14, value_15};
          bytes_18 = __builtin_alloca(::BareRuby::joined_length(parts_17));
          region_9 = ::BareRuby::join(parts_17, bytes_18);
          arg_10 = &region_9;
          ::BareRuby::Object::show(arg_10);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_19{&main_object};
            int32_t a_20{};
            ::BareRuby::Nilable<int32_t> b_21{};
            ::BareRuby::String* arg_26{};
            int32_t value_28{};
            ::BareRuby::String* text_29{};
            int32_t value_30{};
            ::BareRuby::String* text_31{};
            int32_t value_33{};
            ::BareRuby::String* text_34{};
            std::array<const ::BareRuby::String*, 6> parts_36{};
            void* bytes_37{};
            ::BareRuby::String* arg_38{};
            ::BareRuby::String* value_39{};
            ::BareRuby::String* value_42{};
            ::BareRuby::String* value_43{};
            int32_t value_45{};
            ::BareRuby::String* text_46{};
            ::BareRuby::String region_47{};
            std::array<const ::BareRuby::String*, 2> parts_48{};
            void* bytes_49{};
            std::array<const ::BareRuby::String*, 3> parts_50{};
            void* bytes_51{};
            ::BareRuby::String* arg_52{};
            ::BareRuby::Nilable<int32_t> value_54{};
            ::BareRuby::String* text_55{};
            ::BareRuby::String* text_56{};
            ::BareRuby::String* value_57{};
            std::array<const ::BareRuby::String*, 5> parts_60{};
            void* bytes_61{};
            ::BareRuby::String* value_62{};
            ::BareRuby::String region_22{};
            ::BareRuby::String region_23{};
            ::BareRuby::String region_24{};
            ::BareRuby::String region_25{};
            a_20 = 1;
            value_28 = a_20;
            text_29 = ::BareRuby::Integer::digit(value_28);
            a_20 = 2;
            value_30 = a_20;
            text_31 = ::BareRuby::Integer::digit(value_30);
            value_33 = a_20;
            text_34 = ::BareRuby::Integer::digit(value_33);
            parts_36 = {&::BareRuby::aot::string_27, text_29, text_31, &::BareRuby::aot::string_32, text_34, &::BareRuby::aot::string_35};
            bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
            region_22 = ::BareRuby::join(parts_36, bytes_37);
            arg_26 = &region_22;
            ::BareRuby::Object::show(arg_26);
            value_39 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
            value_43 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_44));
            value_45 = a_20;
            text_46 = ::BareRuby::Integer::digit(value_45);
            parts_48 = {value_43, text_46};
            bytes_49 = __builtin_alloca(::BareRuby::joined_length(parts_48));
            region_47 = ::BareRuby::join(parts_48, bytes_49);
            value_42 = &region_47;
            parts_50 = {value_39, &::BareRuby::aot::string_41, value_42};
            bytes_51 = __builtin_alloca(::BareRuby::joined_length(parts_50));
            region_23 = ::BareRuby::join(parts_50, bytes_51);
            arg_38 = &region_23;
            ::BareRuby::Object::show(arg_38);
            ::BareRuby::aot::leave_3(self_19, 1);
            ::BareRuby::aot::leave_3(self_19, 2);
            b_21 = ::BareRuby::Nilable<int32_t>{};
            if (::BareRuby::Integer::eq(a_20, 1)) {
              b_21 = ::BareRuby::Nilable<int32_t>{true, 3};
            }
            value_54 = b_21;
            text_55 = (value_54.present ? ::BareRuby::Integer::digit(value_54.value) : ::BareRuby::aot::to_s_1());
            text_56 = ::BareRuby::aot::to_s_1();
            value_57 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_58);
            parts_60 = {&::BareRuby::aot::string_53, text_55, text_56, value_57, &::BareRuby::aot::string_59};
            bytes_61 = __builtin_alloca(::BareRuby::joined_length(parts_60));
            region_24 = ::BareRuby::join(parts_60, bytes_61);
            arg_52 = &region_24;
            ::BareRuby::Object::show(arg_52);
            value_62 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_63));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%d ", text->length);
          std::fwrite(text->bytes, 1, text->length, stdout);
          std::printf("\\n");
        }
        BareRuby::String* BareRuby::Integer::digit(int32_t value) {
          static const char digits[] = "0123456789";
          static BareRuby::String texts[10];
          texts[value] = {digits + value, 1};
          return &texts[value];
        }
        bool BareRuby::Integer::eq(int32_t left, int32_t right) { return left == right; }
      CPP

      let(:expected_output) { <<~TEXT }
        6 <12
        2>
        1 a
        1 b
        4 a-b2
        1 c
        1 c
        1 d
        3 c2d
        4 [é]
        1 e
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s creates objects" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Unit
          def initialize(text)
            @text = text
          end
          def text = @text
        end
        class Pin
          def initialize(name)
            @name = name
          end
          def to_s = Unit.new(@name).text || ""
        end
        show("(#{Pin.new("a")}#{Pin.new("b")})")
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_21{"", 0};
        const ::BareRuby::String string_25{"(", 1};
        const ::BareRuby::String string_27{"a", 1};
        const ::BareRuby::String string_32{"b", 1};
        const ::BareRuby::String string_36{")", 1};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct Unit_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::String* name{};
        };
        struct Unit_2 {
          ::BareRuby::String* text{};
        };
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
        ::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
        ::BareRuby::String* text_6(::BareRuby::aot::Unit_2*);
        ::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Unit_2*);
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_9, ::BareRuby::String* forwarded_10) {
          *region_9 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_7(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2* region_11, ::BareRuby::String* forwarded_12) {
          *region_11 = ::BareRuby::aot::Unit_2{};
          ::BareRuby::aot::initialize_5(region_11, forwarded_12);
          return region_11;
        }
        ::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2* self_13, ::BareRuby::String* text_14) {
          return (self_13->text = text_14);
        }
        ::BareRuby::String* text_6(::BareRuby::aot::Unit_2* self_15) {
          return self_15->text;
        }
        ::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1* self_16, ::BareRuby::String* name_17) {
          return (self_16->name = name_17);
        }
        ::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1* self_18, ::BareRuby::aot::Unit_2* region_19) {
          ::BareRuby::String* left_20{};
          if ((left_20 = ::BareRuby::aot::text_6(::BareRuby::aot::new_4(region_19, self_18->name))) != nullptr) {
            return left_20;
          } else {
            return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_21);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::String* arg_24{};
            ::BareRuby::aot::Pin_1* value_26{};
            ::BareRuby::aot::Pin_1 region_28{};
            ::BareRuby::String* text_29{};
            ::BareRuby::aot::Unit_2 region_30{};
            ::BareRuby::aot::Pin_1* value_31{};
            ::BareRuby::aot::Pin_1 region_33{};
            ::BareRuby::String* text_34{};
            ::BareRuby::aot::Unit_2 region_35{};
            std::array<const ::BareRuby::String*, 4> parts_37{};
            void* bytes_38{};
            ::BareRuby::String region_23{};
            value_26 = ::BareRuby::aot::new_3(&region_28, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27));
            text_29 = ::BareRuby::aot::to_s_8(value_26, &region_30);
            value_31 = ::BareRuby::aot::new_3(&region_33, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32));
            text_34 = ::BareRuby::aot::to_s_8(value_31, &region_35);
            parts_37 = {&::BareRuby::aot::string_25, text_29, text_34, &::BareRuby::aot::string_36};
            bytes_38 = __builtin_alloca(::BareRuby::joined_length(parts_37));
            region_23 = ::BareRuby::join(parts_37, bytes_38);
            arg_24 = &region_23;
            ::BareRuby::Object::show(arg_24);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("(ab)\n") }
    end

    context "with an interpolated value whose to_s has a default value" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Integer
          def to_s(text = "ten") = text
        end
        show("#{1}")
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("ten\n") }
    end

    context "with interpolated values whose to_s gives no string" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :show_object, function: :show_object, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          def to_s = nil
        end
        class NilClass
          def to_s = 7
        end
        class Pin
          def initialize(name)
            @name = name if name
          end
          def to_s = @name
          def self.to_s = :pin
        end
        module Board
          class Led
            def to_s = 2.5
          end
        end
        show("#{258}")
        show("#{nil}")
        show("#{Pin}")
        show("#{Pin.new("a")}")
        show_object("#{Pin.new(nil)}")
        show_object("#{Board::Led.new}")
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
        void BareRuby::Object::show_object(BareRuby::String* text) {
          const int digits = 2 * static_cast<int>(sizeof(void*));
          std::printf("%.*s %d\\n", text->length - digits - 1, text->bytes, text->bytes[text->length - 1] == '>');
        }
      CPP

      let(:expected_output) { <<~TEXT }
        #<Integer:0x0000000000000102>
        #<NilClass:0x0000000000000000>
        #<Class:0x0000000000000000>
        a
        #<Pin:0x 1
        #<Board::Led:0x 1
      TEXT

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"pin", 3},
        };

        namespace BareRuby::aot {
        const ::BareRuby::String string_50{"a", 1};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct Led_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::String* name{};
        };
        struct Led_2 {};
        void initialize_3(::BareRuby::aot::Led_2*);
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2*);
        void to_s_7(int32_t);
        int32_t to_s_8();
        ::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        void initialize_10(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1*);
        uint32_t to_s_12();
        float to_s_13(::BareRuby::aot::Led_2*);
        void initialize_3(::BareRuby::aot::Led_2* self_14) {
        }
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1* region_15, ::BareRuby::String* forwarded_16) {
          *region_15 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_9(region_15, forwarded_16);
          return region_15;
        }
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1* region_17) {
          *region_17 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_10(region_17);
          return region_17;
        }
        ::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2* region_18) {
          *region_18 = ::BareRuby::aot::Led_2{};
          ::BareRuby::aot::initialize_3(region_18);
          return region_18;
        }
        void to_s_7(int32_t self_19) {
        }
        int32_t to_s_8() {
          return 7;
        }
        ::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1* self_20, ::BareRuby::String* name_21) {
          return (self_20->name = name_21);
        }
        void initialize_10(::BareRuby::aot::Pin_1* self_22) {
        }
        ::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1* self_23) {
          return self_23->name;
        }
        uint32_t to_s_12() {
          return 1u;
        }
        float to_s_13(::BareRuby::aot::Led_2* self_24) {
          return 2.5f;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::String* arg_32{};
            int32_t value_33{};
            ::BareRuby::String* text_34{};
            ::BareRuby::NamedText<7> named_35{};
            std::array<const ::BareRuby::String*, 1> parts_36{};
            void* bytes_37{};
            ::BareRuby::String* arg_38{};
            ::BareRuby::String* text_39{};
            ::BareRuby::NamedText<8> named_40{};
            std::array<const ::BareRuby::String*, 1> parts_41{};
            void* bytes_42{};
            ::BareRuby::String* arg_43{};
            ::BareRuby::String* text_44{};
            ::BareRuby::NamedText<5> named_45{};
            std::array<const ::BareRuby::String*, 1> parts_46{};
            void* bytes_47{};
            ::BareRuby::String* arg_48{};
            ::BareRuby::aot::Pin_1* value_49{};
            ::BareRuby::aot::Pin_1 region_51{};
            ::BareRuby::String* text_52{};
            ::BareRuby::NamedText<3> named_53{};
            ::BareRuby::String* given_54{};
            std::array<const ::BareRuby::String*, 1> parts_55{};
            void* bytes_56{};
            ::BareRuby::String* arg_57{};
            ::BareRuby::aot::Pin_1* value_58{};
            ::BareRuby::aot::Pin_1 region_59{};
            ::BareRuby::String* text_60{};
            ::BareRuby::NamedText<3> named_61{};
            ::BareRuby::String* given_62{};
            std::array<const ::BareRuby::String*, 1> parts_63{};
            void* bytes_64{};
            ::BareRuby::String* arg_65{};
            ::BareRuby::aot::Led_2* value_66{};
            ::BareRuby::aot::Led_2 region_67{};
            ::BareRuby::String* text_68{};
            ::BareRuby::NamedText<10> named_69{};
            std::array<const ::BareRuby::String*, 1> parts_70{};
            void* bytes_71{};
            ::BareRuby::String region_26{};
            ::BareRuby::String region_27{};
            ::BareRuby::String region_28{};
            ::BareRuby::String region_29{};
            ::BareRuby::String region_30{};
            ::BareRuby::String region_31{};
            value_33 = 258;
            text_34 = (::BareRuby::aot::to_s_7(value_33), named_35.write("Integer", value_33));
            parts_36 = {text_34};
            bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
            region_26 = ::BareRuby::join(parts_36, bytes_37);
            arg_32 = &region_26;
            ::BareRuby::Object::show(arg_32);
            text_39 = (::BareRuby::aot::to_s_8(), named_40.write("NilClass", nullptr));
            parts_41 = {text_39};
            bytes_42 = __builtin_alloca(::BareRuby::joined_length(parts_41));
            region_27 = ::BareRuby::join(parts_41, bytes_42);
            arg_38 = &region_27;
            ::BareRuby::Object::show(arg_38);
            text_44 = (::BareRuby::aot::to_s_12(), named_45.write("Class", nullptr));
            parts_46 = {text_44};
            bytes_47 = __builtin_alloca(::BareRuby::joined_length(parts_46));
            region_28 = ::BareRuby::join(parts_46, bytes_47);
            arg_43 = &region_28;
            ::BareRuby::Object::show(arg_43);
            value_49 = ::BareRuby::aot::new_4(&region_51, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
            text_52 = ((given_54 = ::BareRuby::aot::to_s_11(value_49)) != nullptr ? given_54 : named_53.write("Pin", value_49));
            parts_55 = {text_52};
            bytes_56 = __builtin_alloca(::BareRuby::joined_length(parts_55));
            region_29 = ::BareRuby::join(parts_55, bytes_56);
            arg_48 = &region_29;
            ::BareRuby::Object::show(arg_48);
            value_58 = ::BareRuby::aot::new_5(&region_59);
            text_60 = ((given_62 = ::BareRuby::aot::to_s_11(value_58)) != nullptr ? given_62 : named_61.write("Pin", value_58));
            parts_63 = {text_60};
            bytes_64 = __builtin_alloca(::BareRuby::joined_length(parts_63));
            region_30 = ::BareRuby::join(parts_63, bytes_64);
            arg_57 = &region_30;
            ::BareRuby::Object::show_object(arg_57);
            value_66 = ::BareRuby::aot::new_6(&region_67);
            text_68 = (::BareRuby::aot::to_s_13(value_66), named_69.write("Board::Led", value_66));
            parts_70 = {text_68};
            bytes_71 = __builtin_alloca(::BareRuby::joined_length(parts_70));
            region_31 = ::BareRuby::join(parts_70, bytes_71);
            arg_65 = &region_31;
            ::BareRuby::Object::show_object(arg_65);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value of a class without to_s" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
        end
        "<#{Pin.new}>"
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:11: no definition of 'to_s' accepts this call") }
    end

    context "with an interpolated value whose to_s requires an argument" do
      let(:source) { <<~'RUBY' }
        class Integer
          def to_s(base) = ""
        end
        "#{1}"
      RUBY

      let(:message) { "main.rb:4: wrong number of arguments (given 0, expected 1)" }

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with an interpolated value whose to_s fails both for nil and for the other value" do
      let(:source) { <<~'RUBY' }
        class NilClass
          def to_s(base) = ""
        end
        def text(given) = "#{1.5 if given}"
        text(true)
      RUBY

      let(:message) { "main.rb:4: wrong number of arguments (given 0, expected 1)" }

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with interpolated values whose to_s is missing for nil and raises" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          def to_s = "number"
        end
        class Pin
          def to_s = Primitive.raise_exception(NameError)
        end
        def step(text)
          show(text)
          text
        end
        def number(given)
          value = (3 if given)
          show("#{step("a")}#{value}#{step("b")}")
        rescue NoMethodError
          show("no number")
        end
        def pin
          show("#{step("c")}#{Pin.new}#{step("d")}")
        rescue NameError
          show("no name")
        end
        number(true)
        number(false)
        pin
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_20{"number", 6};
        const ::BareRuby::String string_31{"a", 1};
        const ::BareRuby::String string_35{"b", 1};
        const ::BareRuby::String string_40{"no number", 9};
        const ::BareRuby::String string_45{"c", 1};
        const ::BareRuby::String string_50{"no name", 7};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct NameError_2;
        struct NoMethodError_3;
        struct Object {};
        struct Pin_1 {};
        struct NameError_2 {};
        struct NoMethodError_3 {};
        [[noreturn]] void fail_NoMethodError_4();
        void initialize_5(::BareRuby::aot::Pin_1*);
        void initialize_6(::BareRuby::aot::NameError_2*);
        void initialize_7(::BareRuby::aot::NoMethodError_3*);
        ::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_9(int32_t);
        [[noreturn]] void to_s_10(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* step_11(::BareRuby::aot::Object*, ::BareRuby::String*);
        void number_12(::BareRuby::aot::Object*, bool);
        void pin_13(::BareRuby::aot::Object*);
        [[noreturn]] void fail_NoMethodError_4() {
          ::BareRuby::aot::NoMethodError_3* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_14);
          throw region_14;
        }
        void initialize_5(::BareRuby::aot::Pin_1* self_15) {
        }
        void initialize_6(::BareRuby::aot::NameError_2* self_16) {
        }
        void initialize_7(::BareRuby::aot::NoMethodError_3* self_17) {
        }
        ::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1* region_18) {
          *region_18 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_5(region_18);
          return region_18;
        }
        ::BareRuby::String* to_s_9(int32_t self_19) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        [[noreturn]] void to_s_10(::BareRuby::aot::Pin_1* self_21) {
          ::BareRuby::aot::NameError_2* region_22 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_22);
          throw region_22;
        }
        ::BareRuby::String* step_11(::BareRuby::aot::Object* self_23, ::BareRuby::String* text_24) {
          ::BareRuby::Object::show(text_24);
          return text_24;
        }
        void number_12(::BareRuby::aot::Object* self_25, bool given_26) {
          ::BareRuby::Nilable<int32_t> value_27{};
          ::BareRuby::String* arg_29{};
          ::BareRuby::String* value_30{};
          ::BareRuby::Nilable<int32_t> value_32{};
          ::BareRuby::String* text_33{};
          ::BareRuby::String* value_34{};
          std::array<const ::BareRuby::String*, 3> parts_36{};
          void* bytes_37{};
          {
            const std::size_t top_41 = ::BareRuby::exception_top;
            try {
              ::BareRuby::String region_28{};
              if (given_26) {
                value_27 = ::BareRuby::Nilable<int32_t>{true, 3};
              } else {
                value_27 = ::BareRuby::Nilable<int32_t>{};
              }
              value_30 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_31));
              value_32 = value_27;
              text_33 = (value_32.present ? ::BareRuby::aot::to_s_9(value_32.value) : (::BareRuby::aot::fail_NoMethodError_4(), nullptr));
              value_34 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_35));
              parts_36 = {value_30, text_33, value_34};
              bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
              region_28 = ::BareRuby::join(parts_36, bytes_37);
              arg_29 = &region_28;
              ::BareRuby::Object::show(arg_29);
            } catch (::BareRuby::aot::NoMethodError_3* exception_38) {
              ::BareRuby::Handling handling_39{exception_38};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
              ::BareRuby::exception_top = top_41;
            }
          }
        }
        void pin_13(::BareRuby::aot::Object* self_42) {
          ::BareRuby::String* value_44{};
          ::BareRuby::aot::Pin_1* value_46{};
          ::BareRuby::aot::Pin_1 region_47{};
          {
            const std::size_t top_51 = ::BareRuby::exception_top;
            try {
              ::BareRuby::String region_43{};
              value_44 = ::BareRuby::aot::step_11(self_42, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_45));
              value_46 = ::BareRuby::aot::new_8(&region_47);
              (::BareRuby::aot::to_s_10(value_46), nullptr);
            } catch (::BareRuby::aot::NameError_2* exception_48) {
              ::BareRuby::Handling handling_49{exception_48};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
              ::BareRuby::exception_top = top_51;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_52{&main_object};
              ::BareRuby::aot::number_12(self_52, true);
              ::BareRuby::aot::number_12(self_52, false);
              ::BareRuby::aot::pin_13(self_52);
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
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s %zu\\n", text->length, text->bytes, BareRuby::exception_top);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        a 0
        b 0
        anumberb 0
        a 0
        no number 1
        c 0
        no name 1
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s requires an argument and that may be nil" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ArgumentError < StandardError
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NilClass
          def to_s = "none"
        end
        class Pin
          def to_s(base) = "pin"
        end
        def pin(given)
          value = (Pin.new if given)
          show("#{value}")
        rescue ArgumentError
          show("no text")
        end
        pin(false)
        pin(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_13{"none", 4};
        const ::BareRuby::String string_26{"no text", 7};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct ArgumentError_2;
        struct Object {};
        struct Pin_1 {};
        struct ArgumentError_2 {};
        [[noreturn]] void fail_ArgumentError_3();
        void initialize_4(::BareRuby::aot::Pin_1*);
        void initialize_5(::BareRuby::aot::ArgumentError_2*);
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_7();
        void pin_8(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_ArgumentError_3() {
          ::BareRuby::aot::ArgumentError_2* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_9);
          throw region_9;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_10) {
        }
        void initialize_5(::BareRuby::aot::ArgumentError_2* self_11) {
        }
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_12) {
          *region_12 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_12);
          return region_12;
        }
        ::BareRuby::String* to_s_7() {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_13);
        }
        void pin_8(::BareRuby::aot::Object* self_14, bool given_15) {
          ::BareRuby::aot::Pin_1* value_16{};
          ::BareRuby::String* arg_19{};
          ::BareRuby::aot::Pin_1* value_20{};
          ::BareRuby::String* text_21{};
          std::array<const ::BareRuby::String*, 1> parts_22{};
          void* bytes_23{};
          {
            const std::size_t top_27 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_17{};
              ::BareRuby::String region_18{};
              if (given_15) {
                value_16 = ::BareRuby::aot::new_6(&region_17);
              } else {
                value_16 = nullptr;
              }
              value_20 = value_16;
              text_21 = (value_20 != nullptr ? (::BareRuby::aot::fail_ArgumentError_3(), nullptr) : ::BareRuby::aot::to_s_7());
              parts_22 = {text_21};
              bytes_23 = __builtin_alloca(::BareRuby::joined_length(parts_22));
              region_18 = ::BareRuby::join(parts_22, bytes_23);
              arg_19 = &region_18;
              ::BareRuby::Object::show(arg_19);
            } catch (::BareRuby::aot::ArgumentError_2* exception_24) {
              ::BareRuby::Handling handling_25{exception_24};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
              ::BareRuby::exception_top = top_27;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_28{&main_object};
              ::BareRuby::aot::pin_8(self_28, false);
              ::BareRuby::aot::pin_8(self_28, true);
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("none\nno text\n") }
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

    context "with calls with a block that are not expanded" do
      let(:block_prelude) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        module Kernel
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Object < BasicObject
          include Kernel
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Kernel::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t self, int32_t other) { return self + other; }
        bool BareRuby::Integer::less(int32_t self, int32_t other) { return self < other; }
      CPP

      context "with blocks that capture nothing and yields with more arguments than the block takes" do
        let(:source) { <<~RUBY }
          #{block_prelude}def count(v)
            show(v)
            v
          end
          def twice(n)
            return 0 unless block_given?
            a = yield(count(n), count(8))
            yield(a) + 1
          end
          def pass(n)
            yield n if block_given?
            nil
          end
          show(twice(3) { |x| x + 1 })
          pass(1) { |x| nil }
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Object {};
          int32_t count_1(::BareRuby::aot::Object*, int32_t);
          int32_t twice_2(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void pass_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t block_4(int32_t);
          void block_5(int32_t);
          int32_t count_1(::BareRuby::aot::Object* self_6, int32_t v_7) {
            ::BareRuby::Kernel::show(v_7);
            return v_7;
          }
          int32_t twice_2(::BareRuby::aot::Object* self_8, int32_t n_9, ::BareRuby::Proc block_10) {
            int32_t a_11{};
            int32_t arg_12{};
            int32_t arg_13{};
            a_11 = (arg_12 = ::BareRuby::aot::count_1(self_8, n_9), arg_13 = ::BareRuby::aot::count_1(self_8, 8), \
          ::BareRuby::aot::block_4(arg_12));
            return ::BareRuby::Integer::plus(::BareRuby::aot::block_4(a_11), 1);
          }
          void pass_3(::BareRuby::aot::Object* self_14, int32_t n_15, ::BareRuby::Proc block_16) {
            ::BareRuby::aot::block_5(n_15);
          }
          int32_t block_4(int32_t x_17) {
            return ::BareRuby::Integer::plus(x_17, 1);
          }
          void block_5(int32_t x_18) {
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_19{&main_object};
              ::BareRuby::Kernel::show(::BareRuby::aot::twice_2(self_19, 3, ::BareRuby::Proc{1, nullptr}));
              ::BareRuby::aot::pass_3(self_19, 1, ::BareRuby::Proc{2, nullptr});
            }
          }
        CPP

        let(:proc_text) { <<~CPP }
          #pragma once
          #include <cstdint>
          namespace BareRuby {
          struct Proc {
            int32_t literal;
            void* environment;
          };
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(files.fetch("proc.hpp")).to eq(proc_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n8\n6\n") }
      end

      context "with blocks that share the variables of the program, a method and a block around them and self" do
        let(:source) { <<~RUBY }
          #{block_prelude}def one(n) = block_given? ? yield(n) : 0
          def two(n) = block_given? ? yield(n) : 0
          def three(n) = block_given? ? yield(n) : 0
          class Counter
            def scaled(v) = v + 10
            def add(m)
              one(1) do |x|
                m = m + x
                two(2) do |y|
                  m = m + scaled(x + y)
                  m
                end
              end
              m
            end
          end
          t = 5
          i = 0
          while i < 2
            show(three(i) { |x| t = t + x; t })
            i = i + 1
          end
          show(t)
          show(Counter.new.add(4))
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Counter_1;
          struct Environment_2;
          struct Environment_3;
          struct Environment_4;
          struct Object {};
          struct Counter_1 {};
          struct Environment_2 {
            int32_t t_15{};
          };
          struct Environment_3 {
            ::BareRuby::aot::Counter_1* self_16{};
            int32_t m_17{};
          };
          struct Environment_4 {
            int32_t x_18{};
            ::BareRuby::aot::Environment_3* outer{};
          };
          void initialize_5(::BareRuby::aot::Counter_1*);
          ::BareRuby::aot::Counter_1* new_6(::BareRuby::aot::Counter_1*);
          int32_t one_7(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
          int32_t two_8(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
          int32_t three_9(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t scaled_10(::BareRuby::aot::Counter_1*, int32_t);
          int32_t add_11(::BareRuby::aot::Counter_1*, int32_t);
          int32_t block_12(::BareRuby::aot::Environment_3*, int32_t);
          int32_t block_13(::BareRuby::aot::Environment_4*, int32_t);
          int32_t block_14(::BareRuby::aot::Environment_2*, int32_t);
          void initialize_5(::BareRuby::aot::Counter_1* self_19) {
          }
          ::BareRuby::aot::Counter_1* new_6(::BareRuby::aot::Counter_1* region_20) {
            *region_20 = ::BareRuby::aot::Counter_1{};
            ::BareRuby::aot::initialize_5(region_20);
            return region_20;
          }
          int32_t one_7(::BareRuby::aot::Counter_1* self_21, int32_t n_22, ::BareRuby::Proc block_23) {
            return ::BareRuby::aot::block_12(static_cast<::BareRuby::aot::Environment_3*>(block_23.environment), n_22);
          }
          int32_t two_8(::BareRuby::aot::Counter_1* self_24, int32_t n_25, ::BareRuby::Proc block_26) {
            return ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_4*>(block_26.environment), n_25);
          }
          int32_t three_9(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
            return ::BareRuby::aot::block_14(static_cast<::BareRuby::aot::Environment_2*>(block_29.environment), n_28);
          }
          int32_t scaled_10(::BareRuby::aot::Counter_1* self_30, int32_t v_31) {
            return ::BareRuby::Integer::plus(v_31, 10);
          }
          int32_t add_11(::BareRuby::aot::Counter_1* self_32, int32_t m_33) {
            ::BareRuby::aot::Environment_3 region_34{};
            region_34 = ::BareRuby::aot::Environment_3{};
            region_34.self_16 = self_32;
            region_34.m_17 = m_33;
            ::BareRuby::aot::one_7(self_32, 1, ::BareRuby::Proc{1, &region_34});
            return region_34.m_17;
          }
          int32_t block_12(::BareRuby::aot::Environment_3* environment_35, int32_t x_36) {
            int32_t arg_38{};
            int32_t arg_39{};
            ::BareRuby::aot::Environment_4 region_37{};
            region_37 = ::BareRuby::aot::Environment_4{};
            region_37.x_18 = x_36;
            region_37.outer = environment_35;
            environment_35->m_17 = (arg_38 = environment_35->m_17, arg_39 = region_37.x_18, \
          ::BareRuby::Integer::plus(arg_38, arg_39));
            return ::BareRuby::aot::two_8(environment_35->self_16, 2, ::BareRuby::Proc{2, &region_37});
          }
          int32_t block_13(::BareRuby::aot::Environment_4* environment_40, int32_t y_41) {
            int32_t arg_42{};
            int32_t arg_43{};
            int32_t arg_44{};
            int32_t arg_45{};
            environment_40->outer->m_17 = (arg_42 = environment_40->outer->m_17, arg_45 = \
          ::BareRuby::aot::scaled_10(environment_40->outer->self_16, (arg_43 = environment_40->x_18, arg_44 = y_41, \
          ::BareRuby::Integer::plus(arg_43, arg_44))), ::BareRuby::Integer::plus(arg_42, arg_45));
            return environment_40->outer->m_17;
          }
          int32_t block_14(::BareRuby::aot::Environment_2* environment_46, int32_t x_47) {
            int32_t arg_48{};
            int32_t arg_49{};
            environment_46->t_15 = (arg_48 = environment_46->t_15, arg_49 = x_47, \
          ::BareRuby::Integer::plus(arg_48, arg_49));
            return environment_46->t_15;
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_50{&main_object};
              int32_t i_51{};
              ::BareRuby::aot::Counter_1 region_53{};
              ::BareRuby::aot::Environment_2 region_52{};
              region_52 = ::BareRuby::aot::Environment_2{};
              region_52.t_15 = 5;
              i_51 = 0;
              while (::BareRuby::Integer::less(i_51, 2)) {
                ::BareRuby::Kernel::show(::BareRuby::aot::three_9(self_50, i_51, ::BareRuby::Proc{3, &region_52}));
                i_51 = ::BareRuby::Integer::plus(i_51, 1);
              }
              ::BareRuby::Kernel::show(region_52.t_15);
              ::BareRuby::Kernel::show(::BareRuby::aot::add_11(::BareRuby::aot::new_6(&region_53), 4));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("5\n6\n6\n18\n") }
      end

      context "with blocks that expand calls on self" do
        let(:source) { <<~RUBY }
          #{block_prelude}def each_two
            yield 1
            yield 2
          end
          def again(n, &block)
            yield n
            again(n + -1, &block) if 1 < n
            nil
          end
          def add(n) = again(n) { |v| each_two { |w| show(w + v) } }
          add(2)
          again(1) { |v| each_two { |w| show(w + v) } }
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Environment_1;
          struct Environment_2;
          struct Object {};
          struct Environment_1 {
            ::BareRuby::aot::Object* self_8{};
          };
          struct Environment_2 {
            ::BareRuby::aot::Object* self_9{};
          };
          void again_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void again_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void add_5(::BareRuby::aot::Object*, int32_t);
          void block_6(::BareRuby::aot::Environment_2*, int32_t);
          void block_7(::BareRuby::aot::Environment_1*, int32_t);
          void again_3(::BareRuby::aot::Object* self_10, int32_t n_11, ::BareRuby::Proc block_12) {
            ::BareRuby::aot::block_6(static_cast<::BareRuby::aot::Environment_2*>(block_12.environment), n_11);
            if (::BareRuby::Integer::less(1, n_11)) {
              ::BareRuby::aot::again_3(self_10, ::BareRuby::Integer::plus(n_11, -1), block_12);
            }
          }
          void again_4(::BareRuby::aot::Object* self_13, int32_t n_14, ::BareRuby::Proc block_15) {
            ::BareRuby::aot::block_7(static_cast<::BareRuby::aot::Environment_1*>(block_15.environment), n_14);
            if (::BareRuby::Integer::less(1, n_14)) {
              ::BareRuby::aot::again_4(self_13, ::BareRuby::Integer::plus(n_14, -1), block_15);
            }
          }
          void add_5(::BareRuby::aot::Object* self_16, int32_t n_17) {
            ::BareRuby::aot::Environment_2 region_18{};
            region_18 = ::BareRuby::aot::Environment_2{};
            region_18.self_9 = self_16;
            ::BareRuby::aot::again_3(self_16, n_17, ::BareRuby::Proc{1, &region_18});
          }
          void block_6(::BareRuby::aot::Environment_2* environment_19, int32_t v_20) {
            ::BareRuby::aot::Object* self_21{};
            int32_t w_22{};
            int32_t w_23{};
            int32_t arg_24{};
            int32_t arg_25{};
            int32_t arg_26{};
            int32_t arg_27{};
            {
              self_21 = environment_19->self_9;
              {
                w_22 = 1;
                ::BareRuby::Kernel::show((arg_24 = w_22, arg_25 = v_20, ::BareRuby::Integer::plus(arg_24, arg_25)));
              }
              {
                w_23 = 2;
                ::BareRuby::Kernel::show((arg_26 = w_23, arg_27 = v_20, ::BareRuby::Integer::plus(arg_26, arg_27)));
              }
            }
          }
          void block_7(::BareRuby::aot::Environment_1* environment_28, int32_t v_29) {
            ::BareRuby::aot::Object* self_30{};
            int32_t w_31{};
            int32_t w_32{};
            int32_t arg_33{};
            int32_t arg_34{};
            int32_t arg_35{};
            int32_t arg_36{};
            {
              self_30 = environment_28->self_8;
              {
                w_31 = 1;
                ::BareRuby::Kernel::show((arg_33 = w_31, arg_34 = v_29, ::BareRuby::Integer::plus(arg_33, arg_34)));
              }
              {
                w_32 = 2;
                ::BareRuby::Kernel::show((arg_35 = w_32, arg_36 = v_29, ::BareRuby::Integer::plus(arg_35, arg_36)));
              }
            }
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_37{&main_object};
              ::BareRuby::aot::Environment_1 region_38{};
              region_38 = ::BareRuby::aot::Environment_1{};
              region_38.self_8 = self_37;
              ::BareRuby::aot::add_5(self_37, 2);
              ::BareRuby::aot::again_4(self_37, 1, ::BareRuby::Proc{2, &region_38});
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n4\n2\n3\n2\n3\n") }
      end

      context "with a block that uses an instance variable and expands a call on an instance of another class" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Flag
            def initialize
              @value = true
            end
            def once = yield(5)
          end
          class Counter
            def initialize
              @value = 7
            end
            def again(n, &block)
              yield n
              again(n + -1, &block) if 1 < n
              nil
            end
            def count(n)
              again(n) do |v|
                Flag.new.once { |w| show(w + v) }
                @value = @value + 1
                show(@value)
                nil
              end
            end
          end
          Counter.new.count(2)
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Counter_1;
          struct Flag_2;
          struct Environment_3;
          struct Object {};
          struct Counter_1 {
            ::BareRuby::Nilable<int32_t> value{};
          };
          struct Flag_2 {
            uint8_t value{2};
          };
          struct Environment_3 {
            ::BareRuby::aot::Counter_1* self_11{};
          };
          ::BareRuby::aot::Counter_1* new_4(::BareRuby::aot::Counter_1*);
          ::BareRuby::aot::Flag_2* new_5(::BareRuby::aot::Flag_2*);
          bool initialize_6(::BareRuby::aot::Flag_2*);
          int32_t initialize_7(::BareRuby::aot::Counter_1*);
          void again_8(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
          void count_9(::BareRuby::aot::Counter_1*, int32_t);
          void block_10(::BareRuby::aot::Environment_3*, int32_t);
          ::BareRuby::aot::Counter_1* new_4(::BareRuby::aot::Counter_1* region_12) {
            *region_12 = ::BareRuby::aot::Counter_1{};
            ::BareRuby::aot::initialize_7(region_12);
            return region_12;
          }
          ::BareRuby::aot::Flag_2* new_5(::BareRuby::aot::Flag_2* region_13) {
            *region_13 = ::BareRuby::aot::Flag_2{};
            ::BareRuby::aot::initialize_6(region_13);
            return region_13;
          }
          bool initialize_6(::BareRuby::aot::Flag_2* self_14) {
            return ((self_14->value = static_cast<uint8_t>(true)) == 1);
          }
          int32_t initialize_7(::BareRuby::aot::Counter_1* self_15) {
            return (self_15->value = ::BareRuby::Nilable<int32_t>{true, 7}).value;
          }
          void again_8(::BareRuby::aot::Counter_1* self_16, int32_t n_17, ::BareRuby::Proc block_18) {
            ::BareRuby::aot::block_10(static_cast<::BareRuby::aot::Environment_3*>(block_18.environment), n_17);
            if (::BareRuby::Integer::less(1, n_17)) {
              ::BareRuby::aot::again_8(self_16, ::BareRuby::Integer::plus(n_17, -1), block_18);
            }
          }
          void count_9(::BareRuby::aot::Counter_1* self_19, int32_t n_20) {
            ::BareRuby::aot::Environment_3 region_21{};
            region_21 = ::BareRuby::aot::Environment_3{};
            region_21.self_11 = self_19;
            ::BareRuby::aot::again_8(self_19, n_20, ::BareRuby::Proc{1, &region_21});
          }
          void block_10(::BareRuby::aot::Environment_3* environment_22, int32_t v_23) {
            ::BareRuby::aot::Flag_2* self_24{};
            int32_t w_25{};
            int32_t arg_27{};
            int32_t arg_28{};
            ::BareRuby::Nilable<int32_t> arg_29{};
            ::BareRuby::Nilable<int32_t> arg_30{};
            {
              ::BareRuby::aot::Flag_2 region_26{};
              self_24 = ::BareRuby::aot::new_5(&region_26);
              {
                w_25 = 5;
                ::BareRuby::Kernel::show((arg_27 = w_25, arg_28 = v_23, ::BareRuby::Integer::plus(arg_27, arg_28)));
              }
            }
            environment_22->self_11->value = ::BareRuby::Nilable<int32_t>{true, (arg_29 = \
          environment_22->self_11->value, (arg_29.present ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::Integer::plus(arg_29.value, 1))};
            (arg_30 = environment_22->self_11->value, (arg_30.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_30.value)) : std::terminate()));
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_31{&main_object};
              ::BareRuby::aot::Counter_1 region_32{};
              ::BareRuby::aot::count_9(::BareRuby::aot::new_4(&region_32), 2);
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n8\n6\n9\n") }
      end

      context "with yields that pass fewer arguments than the block takes and keywords" do
        let(:source) { <<~RUBY }
          #{block_prelude}def one(n) = block_given? ? yield(n) + yield(n, 2, 3) : 0
          def two(n) = block_given? ? yield(n) : 0
          def three(n) = block_given? ? yield(n) : 0
          def pair(n) = block_given? ? yield(n, n + 1) : 0
          def keys(n) = block_given? ? yield(n, k: n + 1) : 0
          show(one(1) { |a, b = (a + 10), c| c ? 100 : a + b })
          show(two(2) { |a, b = 5| three(a) { |x| b = b + x }; b })
          show(pair(1) { |a, b = 100, c| a + b + c })
          show(keys(3) { |a, j: 20, k: 30| a + j + k })
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Environment_1;
          struct Environment_2;
          struct Object {};
          struct Environment_1 {
            ::BareRuby::aot::Object* self_14{};
          };
          struct Environment_2 {
            int32_t b_15{};
          };
          int32_t one_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t two_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t three_5(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t pair_6(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t keys_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t block_8(int32_t);
          int32_t block_9(int32_t, int32_t, ::BareRuby::Nilable<int32_t>);
          int32_t block_10(::BareRuby::aot::Environment_1*, int32_t);
          int32_t block_11(::BareRuby::aot::Environment_2*, int32_t);
          int32_t block_12(int32_t, int32_t);
          int32_t block_13(int32_t, int32_t);
          int32_t one_3(::BareRuby::aot::Object* self_16, int32_t n_17, ::BareRuby::Proc block_18) {
            int32_t arg_19{};
            int32_t arg_20{};
            return (arg_19 = ::BareRuby::aot::block_8(n_17), arg_20 = ::BareRuby::aot::block_9(n_17, 2, \
          ::BareRuby::Nilable<int32_t>{true, 3}), ::BareRuby::Integer::plus(arg_19, arg_20));
          }
          int32_t two_4(::BareRuby::aot::Object* self_21, int32_t n_22, ::BareRuby::Proc block_23) {
            return ::BareRuby::aot::block_10(static_cast<::BareRuby::aot::Environment_1*>(block_23.environment), n_22);
          }
          int32_t three_5(::BareRuby::aot::Object* self_24, int32_t n_25, ::BareRuby::Proc block_26) {
            return ::BareRuby::aot::block_11(static_cast<::BareRuby::aot::Environment_2*>(block_26.environment), n_25);
          }
          int32_t pair_6(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
            int32_t arg_30{};
            int32_t arg_31{};
            return (arg_30 = n_28, arg_31 = ::BareRuby::Integer::plus(n_28, 1), ::BareRuby::aot::block_12(arg_30, arg_31));
          }
          int32_t keys_7(::BareRuby::aot::Object* self_32, int32_t n_33, ::BareRuby::Proc block_34) {
            int32_t arg_35{};
            int32_t arg_36{};
            return (arg_35 = n_33, arg_36 = ::BareRuby::Integer::plus(n_33, 1), ::BareRuby::aot::block_13(arg_35, arg_36));
          }
          int32_t block_8(int32_t a_37) {
            int32_t b_38{};
            ::BareRuby::Nilable<int32_t> c_39{};
            int32_t arg_40{};
            int32_t arg_41{};
            b_38 = ::BareRuby::Integer::plus(a_37, 10);
            if (c_39.present) {
              return 100;
            } else {
              return (arg_40 = a_37, arg_41 = b_38, ::BareRuby::Integer::plus(arg_40, arg_41));
            }
          }
          int32_t block_9(int32_t a_42, int32_t b_43, ::BareRuby::Nilable<int32_t> c_44) {
            int32_t arg_45{};
            int32_t arg_46{};
            if (c_44.present) {
              return 100;
            } else {
              return (arg_45 = a_42, arg_46 = b_43, ::BareRuby::Integer::plus(arg_45, arg_46));
            }
          }
          int32_t block_10(::BareRuby::aot::Environment_1* environment_47, int32_t a_48) {
            ::BareRuby::aot::Environment_2 region_49{};
            region_49 = ::BareRuby::aot::Environment_2{};
            region_49.b_15 = 5;
            ::BareRuby::aot::three_5(environment_47->self_14, a_48, ::BareRuby::Proc{3, &region_49});
            return region_49.b_15;
          }
          int32_t block_11(::BareRuby::aot::Environment_2* environment_50, int32_t x_51) {
            int32_t arg_52{};
            int32_t arg_53{};
            return (environment_50->b_15 = (arg_52 = environment_50->b_15, arg_53 = x_51, \
          ::BareRuby::Integer::plus(arg_52, arg_53)));
          }
          int32_t block_12(int32_t a_54, int32_t c_55) {
            int32_t b_56{};
            int32_t arg_57{};
            int32_t arg_58{};
            int32_t arg_59{};
            int32_t arg_60{};
            b_56 = 100;
            return (arg_59 = (arg_57 = a_54, arg_58 = b_56, ::BareRuby::Integer::plus(arg_57, arg_58)), arg_60 = c_55, \
          ::BareRuby::Integer::plus(arg_59, arg_60));
          }
          int32_t block_13(int32_t a_61, int32_t k_62) {
            int32_t j_63{};
            int32_t arg_64{};
            int32_t arg_65{};
            int32_t arg_66{};
            int32_t arg_67{};
            j_63 = 20;
            return (arg_66 = (arg_64 = a_61, arg_65 = j_63, ::BareRuby::Integer::plus(arg_64, arg_65)), arg_67 = k_62, \
          ::BareRuby::Integer::plus(arg_66, arg_67));
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_68{&main_object};
              ::BareRuby::aot::Environment_1 region_69{};
              region_69 = ::BareRuby::aot::Environment_1{};
              region_69.self_14 = self_68;
              ::BareRuby::Kernel::show(::BareRuby::aot::one_3(self_68, 1, ::BareRuby::Proc{1, nullptr}));
              ::BareRuby::Kernel::show(::BareRuby::aot::two_4(self_68, 2, ::BareRuby::Proc{2, &region_69}));
              ::BareRuby::Kernel::show(::BareRuby::aot::pair_6(self_68, 1, ::BareRuby::Proc{4, nullptr}));
              ::BareRuby::Kernel::show(::BareRuby::aot::keys_7(self_68, 3, ::BareRuby::Proc{5, nullptr}));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("112\n7\n103\n27\n") }
      end

      context "with yields of an array to blocks that take its elements" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Array
            def [](i) = Primitive.array_element(i)
          end
          def pair(v) = block_given? ? yield(v) : 0
          def maybe(v) = block_given? ? yield(v) : 0
          def rest(v) = block_given? ? yield(v) : 0
          def comma(v) = block_given? ? yield(v) : 0
          def whole(v) = block_given? ? yield(v) : 0
          show(pair([1, 2]) { |a, b, c| c ? 0 : (a || 0) + (b || 0) })
          show(maybe([5]) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(maybe(nil) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(maybe([]) { |a = 7, b = 8| (a || 0) + (b || 0) })
          show(rest([10, 20]) { |a, b = 5, c| (a || 0) + (b || 0) + (c || 0) })
          show(rest([10, 20, 30, 40]) { |a, b = 5, c| (a || 0) + (b || 0) + (c || 0) })
          show(comma([6, 7]) { |a,| a || 0 })
          show(whole([8, 9]) { |a| a[1] || 0 })
          v = nil
          v = [5] if rest([1]) { |a, b| 0 } < 0
          show(maybe(v) { |a = 7, b = 8| a ? 1 : b })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n13\n8\n15\n35\n60\n6\n9\n8\n") }
      end

      context "with yields of an array that may be nil to a block with default values and one without at its end" do
        let(:source) { <<~RUBY }
          #{block_prelude}def one(v) = block_given? ? yield(v) : 0
          def two(v) = block_given? ? yield(v) : 0
          v = nil
          show(one(v) { |a = 7, b = 8| a ? a + b : b })
          v = [5] if two([1, 2]) { |a, b = 5, c| c ? c + b : 0 } < 8
          show(one(v) { |a = 7, b = 8| a ? a + b : b })
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "array.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Object {};
          int32_t one_1(::BareRuby::aot::Object*, ::BareRuby::Proc);
          int32_t one_2(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Proc);
          int32_t two_3(::BareRuby::aot::Object*, ::BareRuby::Array<int32_t>*, ::BareRuby::Proc);
          int32_t block_4();
          int32_t block_5(::BareRuby::Array<int32_t>*);
          int32_t block_6(::BareRuby::Array<int32_t>*);
          int32_t one_1(::BareRuby::aot::Object* self_7, ::BareRuby::Proc block_8) {
            return ::BareRuby::aot::block_4();
          }
          int32_t one_2(::BareRuby::aot::Object* self_9, ::BareRuby::Array<int32_t>* v_10, ::BareRuby::Proc block_11) {
            return ::BareRuby::aot::block_5(v_10);
          }
          int32_t two_3(::BareRuby::aot::Object* self_12, ::BareRuby::Array<int32_t>* v_13, ::BareRuby::Proc block_14) {
            return ::BareRuby::aot::block_6(v_13);
          }
          int32_t block_4() {
            int32_t b_15{};
            b_15 = 8;
            return b_15;
          }
          int32_t block_5(::BareRuby::Array<int32_t>* values_16) {
            ::BareRuby::Nilable<int32_t> a_17{};
            int32_t b_18{};
            int32_t length_19{};
            ::BareRuby::Nilable<int32_t> arg_20{};
            int32_t arg_21{};
            length_19 = values_16 == nullptr ? 0 : values_16->length;
            if (length_19 > 0) {
              a_17 = ::BareRuby::Nilable<int32_t>{true, values_16->elements[0]};
            } else if (values_16 != nullptr) {
              a_17 = ::BareRuby::Nilable<int32_t>{true, 7};
            }
            if (length_19 > 1) {
              b_18 = values_16->elements[1];
            } else {
              b_18 = 8;
            }
            if (a_17.present) {
              return (arg_20 = a_17, arg_21 = b_18, (arg_20.present ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::Integer::plus(arg_20.value, arg_21));
            } else {
              return b_18;
            }
          }
          int32_t block_6(::BareRuby::Array<int32_t>* values_22) {
            ::BareRuby::Nilable<int32_t> a_23{};
            int32_t b_24{};
            ::BareRuby::Nilable<int32_t> c_25{};
            int32_t length_26{};
            int32_t taken_27{};
            ::BareRuby::Nilable<int32_t> arg_28{};
            int32_t arg_29{};
            length_26 = values_22->length;
            taken_27 = length_26 < 2 ? 0 : length_26 < 3 ? length_26 - 2 : 1;
            if (length_26 > 0) {
              a_23 = ::BareRuby::Nilable<int32_t>{true, values_22->elements[0]};
            }
            if (taken_27 > 0) {
              b_24 = values_22->elements[1];
            } else {
              b_24 = 5;
            }
            if (length_26 > 1 + taken_27) {
              c_25 = ::BareRuby::Nilable<int32_t>{true, values_22->elements[1 + taken_27]};
            }
            if (c_25.present) {
              return (arg_28 = c_25, arg_29 = b_24, (arg_28.present ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::Integer::plus(arg_28.value, arg_29));
            } else {
              return 0;
            }
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_30{&main_object};
              ::BareRuby::Array<int32_t>* v_31{};
              ::BareRuby::ArrayRegion<int32_t, 2> region_33{};
              ::BareRuby::ArrayRegion<int32_t, 1> region_32{};
              v_31 = nullptr;
              ::BareRuby::Kernel::show(::BareRuby::aot::one_1(self_30, ::BareRuby::Proc{1, nullptr}));
              if (::BareRuby::Integer::less(::BareRuby::aot::two_3(self_30, region_33.assign({1, 2}), \
          ::BareRuby::Proc{2, nullptr}), 8)) {
                v_31 = region_32.assign({5});
              }
              ::BareRuby::Kernel::show(::BareRuby::aot::one_2(self_30, v_31, ::BareRuby::Proc{3, nullptr}));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("8\n13\n") }
      end

      context "with yields that call one of several blocks" do
        let(:source) { <<~RUBY }
          #{block_prelude}def count(n)
            show(n)
            n + 1
          end
          def pick(n) = block_given? ? yield(n, count(n)) : 0
          def once(n)
            yield n if block_given?
            nil
          end
          t = 1
          show(pick(1) { |a, b| b + t })
          show(pick(2) { |a, b| 7 })
          show(pick(3) { |a, b| b = nil if a < 9; b ? 1 : a })
          once(4) { |a| t = a; nil }
          once(5) { |a| nil }
          show(t)
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Environment_1;
          struct Object {};
          struct Environment_1 {
            int32_t t_10{};
          };
          int32_t count_2(::BareRuby::aot::Object*, int32_t);
          int32_t pick_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void once_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t block_5(::BareRuby::aot::Environment_1*, int32_t, int32_t);
          int32_t block_6(int32_t, int32_t);
          int32_t block_7(int32_t, ::BareRuby::Nilable<int32_t>);
          void block_8(::BareRuby::aot::Environment_1*, int32_t);
          void block_9(int32_t);
          int32_t count_2(::BareRuby::aot::Object* self_11, int32_t n_12) {
            ::BareRuby::Kernel::show(n_12);
            return ::BareRuby::Integer::plus(n_12, 1);
          }
          int32_t pick_3(::BareRuby::aot::Object* self_13, int32_t n_14, ::BareRuby::Proc block_15) {
            int32_t arg_16{};
            int32_t arg_17{};
            return (arg_16 = n_14, arg_17 = ::BareRuby::aot::count_2(self_13, n_14), (block_15.literal == 1 ? \
          ::BareRuby::aot::block_5(static_cast<::BareRuby::aot::Environment_1*>(block_15.environment), arg_16, arg_17) : \
          block_15.literal == 2 ? ::BareRuby::aot::block_6(arg_16, arg_17) : \
          ::BareRuby::aot::block_7(arg_16, ::BareRuby::Nilable<int32_t>{true, arg_17})));
          }
          void once_4(::BareRuby::aot::Object* self_18, int32_t n_19, ::BareRuby::Proc block_20) {
            (block_20.literal == 4 ? \
          ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_1*>(block_20.environment), n_19) : \
          ::BareRuby::aot::block_9(n_19));
          }
          int32_t block_5(::BareRuby::aot::Environment_1* environment_21, int32_t a_22, int32_t b_23) {
            int32_t arg_24{};
            int32_t arg_25{};
            return (arg_24 = b_23, arg_25 = environment_21->t_10, ::BareRuby::Integer::plus(arg_24, arg_25));
          }
          int32_t block_6(int32_t a_26, int32_t b_27) {
            return 7;
          }
          int32_t block_7(int32_t a_28, ::BareRuby::Nilable<int32_t> b_29) {
            if (::BareRuby::Integer::less(a_28, 9)) {
              b_29 = ::BareRuby::Nilable<int32_t>{};
            }
            if (b_29.present) {
              return 1;
            } else {
              return a_28;
            }
          }
          void block_8(::BareRuby::aot::Environment_1* environment_30, int32_t a_31) {
            environment_30->t_10 = a_31;
          }
          void block_9(int32_t a_32) {
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_33{&main_object};
              ::BareRuby::aot::Environment_1 region_34{};
              region_34 = ::BareRuby::aot::Environment_1{};
              region_34.t_10 = 1;
              ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 1, ::BareRuby::Proc{1, &region_34}));
              ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 2, ::BareRuby::Proc{2, nullptr}));
              ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 3, ::BareRuby::Proc{3, nullptr}));
              ::BareRuby::aot::once_4(self_33, 4, ::BareRuby::Proc{4, &region_34});
              ::BareRuby::aot::once_4(self_33, 5, ::BareRuby::Proc{5, nullptr});
              ::BareRuby::Kernel::show(region_34.t_10);
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n3\n2\n7\n3\n3\n4\n") }
      end

      context "with methods that pass on, reassign and return their blocks" do
        let(:source) { <<~RUBY }
          #{block_prelude}def call(n, &b) = b ? yield(n) : -1
          def through(n, &) = call(n, &)
          def swap(n, &b)
            b = nil if n < 1
            m = yield(n)
            b ? m : m + 20
          end
          def keep(&b) = b
          show(through(1) { |x| x + 5 })
          show(swap(0) { |x| x + 6 })
          k = keep { |x| x + 7 }
          show(call(1 + 2, &k))
          k = nil if 0 < 1
          show(call(1, &k))
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Object {};
          int32_t call_1(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t call_2(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t through_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t swap_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          ::BareRuby::Proc keep_5(::BareRuby::aot::Object*, ::BareRuby::Proc);
          int32_t block_6(int32_t);
          int32_t block_7(int32_t);
          int32_t block_8(int32_t);
          int32_t call_1(::BareRuby::aot::Object* self_9, int32_t n_10, ::BareRuby::Proc b_11) {
            return ::BareRuby::aot::block_6(n_10);
          }
          int32_t call_2(::BareRuby::aot::Object* self_12, int32_t n_13, ::BareRuby::Proc b_14) {
            if (b_14.literal != 0) {
              return ((b_14.literal != 0 ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::block_7(n_13));
            } else {
              return -1;
            }
          }
          int32_t through_3(::BareRuby::aot::Object* self_15, int32_t n_16, ::BareRuby::Proc block_17) {
            return ::BareRuby::aot::call_1(self_15, n_16, block_17);
          }
          int32_t swap_4(::BareRuby::aot::Object* self_18, int32_t n_19, ::BareRuby::Proc b_20) {
            ::BareRuby::Proc b_21{b_20};
            int32_t m_22{};
            if (::BareRuby::Integer::less(n_19, 1)) {
              b_21 = ::BareRuby::Proc{};
            }
            m_22 = ((b_20.literal != 0 ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::block_8(n_19));
            if (b_21.literal != 0) {
              return m_22;
            } else {
              return ::BareRuby::Integer::plus(m_22, 20);
            }
          }
          ::BareRuby::Proc keep_5(::BareRuby::aot::Object* self_23, ::BareRuby::Proc b_24) {
            return b_24;
          }
          int32_t block_6(int32_t x_25) {
            return ::BareRuby::Integer::plus(x_25, 5);
          }
          int32_t block_7(int32_t x_26) {
            return ::BareRuby::Integer::plus(x_26, 7);
          }
          int32_t block_8(int32_t x_27) {
            return ::BareRuby::Integer::plus(x_27, 6);
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_28{&main_object};
              ::BareRuby::Proc k_29{};
              int32_t arg_30{};
              ::BareRuby::Proc arg_31{};
              ::BareRuby::Kernel::show(::BareRuby::aot::through_3(self_28, 1, ::BareRuby::Proc{1, nullptr}));
              ::BareRuby::Kernel::show(::BareRuby::aot::swap_4(self_28, 0, ::BareRuby::Proc{2, nullptr}));
              k_29 = ::BareRuby::aot::keep_5(self_28, ::BareRuby::Proc{3, nullptr});
              ::BareRuby::Kernel::show((arg_30 = ::BareRuby::Integer::plus(1, 2), arg_31 = k_29, \
          ::BareRuby::aot::call_2(self_28, arg_30, arg_31)));
              if (::BareRuby::Integer::less(0, 1)) {
                k_29 = ::BareRuby::Proc{};
              }
              ::BareRuby::Kernel::show(::BareRuby::aot::call_2(self_28, 1, k_29));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n26\n10\n-1\n") }
      end

      context "with yields to a block that may be nil or require a keyword" do
        let(:source) { <<~RUBY }
          #{block_prelude}module Kernel
            def raise(c, m) = Primitive.raise_exception(c, m)
          end
          class Exception
            def initialize(message = nil) = nil
          end
          class StandardError < Exception
          end
          class ArgumentError < StandardError
          end
          class LocalJumpError < StandardError
          end
          def keep(&b) = b
          def named(&b) = yield(1, y: 2)
          def given(&b)
            b = nil if 0 < 1
            block_given? ? 1 : 2
          end
          def later(n, &b)
            m = 0
            again(n) do |x|
              b = nil if x < 9
              m = (b ? 100 : 200) + yield(x)
              nil
            end
            m
          end
          def again(n)
            yield n if block_given?
            nil
          end
          def run(n, &b)
            yield(show(n))
          rescue LocalJumpError
            3
          rescue ArgumentError
            4
          end
          k = keep { |x, y: 1| x ? 5 : y }
          k = nil if 0 < 1
          show(run(6, &k))
          show(given(&k))
          k = keep { |x, y:| 7 } if 0 < 1
          show(run(8, &k))
          show(given(&k))
          show(named(&k))
          show(later(9) { |x| x + 1 })
          show(later(1) { |x| x + 1 })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n3\n2\n8\n4\n1\n7\n110\n202\n") }
      end

      context "with supers that hand on the block of the method or give another one" do
        let(:source) { <<~RUBY }
          #{block_prelude}class A
            def m(n) = block_given? ? yield(n) : -1
          end
          class B < A
            def m(n)
              show(super)
              super(n + 1) { |x| x + 100 }
            end
          end
          class C < A
            def m(n, &b)
              b = nil
              again(5) { |x| show(super(n + x)) }
              super(n, &b)
            end
            def again(n)
              yield n if block_given?
              nil
            end
          end
          show(B.new.m(1) { |x| x + 10 })
          show(C.new.m(3) { |x| x + 20 })
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct B_1;
          struct C_2;
          struct Environment_3;
          struct Object {};
          struct B_1 {};
          struct C_2 {};
          struct Environment_3 {
            ::BareRuby::aot::C_2* self_18{};
            int32_t n_19{};
            ::BareRuby::Proc b_20{};
            ::BareRuby::Proc block_21{};
          };
          void initialize_4(::BareRuby::aot::B_1*);
          void initialize_5(::BareRuby::aot::C_2*);
          ::BareRuby::aot::B_1* new_6(::BareRuby::aot::B_1*);
          ::BareRuby::aot::C_2* new_7(::BareRuby::aot::C_2*);
          int32_t m_8(::BareRuby::aot::C_2*, int32_t);
          int32_t m_9(::BareRuby::aot::B_1*, int32_t, ::BareRuby::Proc);
          int32_t m_10(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
          int32_t m_11(::BareRuby::aot::B_1*, int32_t, ::BareRuby::Proc);
          int32_t m_12(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
          void again_13(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
          int32_t block_14(int32_t);
          int32_t block_15(int32_t);
          int32_t block_16(int32_t);
          void block_17(::BareRuby::aot::Environment_3*, int32_t);
          void initialize_4(::BareRuby::aot::B_1* self_22) {
          }
          void initialize_5(::BareRuby::aot::C_2* self_23) {
          }
          ::BareRuby::aot::B_1* new_6(::BareRuby::aot::B_1* region_24) {
            *region_24 = ::BareRuby::aot::B_1{};
            ::BareRuby::aot::initialize_4(region_24);
            return region_24;
          }
          ::BareRuby::aot::C_2* new_7(::BareRuby::aot::C_2* region_25) {
            *region_25 = ::BareRuby::aot::C_2{};
            ::BareRuby::aot::initialize_5(region_25);
            return region_25;
          }
          int32_t m_8(::BareRuby::aot::C_2* self_26, int32_t n_27) {
            return -1;
          }
          int32_t m_9(::BareRuby::aot::B_1* self_28, int32_t n_29, ::BareRuby::Proc block_30) {
            return (block_30.literal == 1 ? ::BareRuby::aot::block_14(n_29) : ::BareRuby::aot::block_15(n_29));
          }
          int32_t m_10(::BareRuby::aot::C_2* self_31, int32_t n_32, ::BareRuby::Proc block_33) {
            return ::BareRuby::aot::block_16(n_32);
          }
          int32_t m_11(::BareRuby::aot::B_1* self_34, int32_t n_35, ::BareRuby::Proc block_36) {
            ::BareRuby::Kernel::show(::BareRuby::aot::m_9(self_34, n_35, block_36));
            return ::BareRuby::aot::m_9(self_34, ::BareRuby::Integer::plus(n_35, 1), ::BareRuby::Proc{1, nullptr});
          }
          int32_t m_12(::BareRuby::aot::C_2* self_37, int32_t n_38, ::BareRuby::Proc b_39) {
            ::BareRuby::aot::Environment_3 region_40{};
            region_40 = ::BareRuby::aot::Environment_3{};
            region_40.self_18 = self_37;
            region_40.n_19 = n_38;
            region_40.b_20 = b_39;
            region_40.block_21 = b_39;
            region_40.b_20 = ::BareRuby::Proc{};
            ::BareRuby::aot::again_13(self_37, 5, ::BareRuby::Proc{2, &region_40});
            return ::BareRuby::aot::m_8(self_37, region_40.n_19);
          }
          void again_13(::BareRuby::aot::C_2* self_41, int32_t n_42, ::BareRuby::Proc block_43) {
            ::BareRuby::aot::block_17(static_cast<::BareRuby::aot::Environment_3*>(block_43.environment), n_42);
          }
          int32_t block_14(int32_t x_44) {
            return ::BareRuby::Integer::plus(x_44, 100);
          }
          int32_t block_15(int32_t x_45) {
            return ::BareRuby::Integer::plus(x_45, 10);
          }
          int32_t block_16(int32_t x_46) {
            return ::BareRuby::Integer::plus(x_46, 20);
          }
          void block_17(::BareRuby::aot::Environment_3* environment_47, int32_t x_48) {
            int32_t arg_49{};
            int32_t arg_50{};
            ::BareRuby::Kernel::show(::BareRuby::aot::m_10(environment_47->self_18, (arg_49 = environment_47->n_19, \
          arg_50 = x_48, ::BareRuby::Integer::plus(arg_49, arg_50)), environment_47->block_21));
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_51{&main_object};
              ::BareRuby::aot::B_1 region_52{};
              ::BareRuby::aot::C_2 region_53{};
              ::BareRuby::Kernel::show(::BareRuby::aot::m_11(::BareRuby::aot::new_6(&region_52), 1, \
          ::BareRuby::Proc{3, nullptr}));
              ::BareRuby::Kernel::show(::BareRuby::aot::m_12(::BareRuby::aot::new_7(&region_53), 3, \
          ::BareRuby::Proc{4, nullptr}));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("11\n102\n28\n-1\n") }
      end

      context "with blocks passed to receivers that may be nil" do
        let(:source) { <<~RUBY }
          #{block_prelude}class A
            def m(n) = block_given? ? yield(n) : -1
          end
          class NilClass
            def m(n) = block_given? ? yield(n) + 100 : -2
          end
          def keep(&b) = b
          t = 1
          i = 0
          while i < 2
            a = A.new
            a = nil if 0 < i
            k = keep { |x| x + 5 }
            k = nil if i < 1
            show(a.m(i + 1) { |x| t = t + x; t })
            show(a.m(3, &k))
            i = i + 1
          end
          show(a&.m(4) { |x| 0 } || 9)
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct A_1;
          struct Environment_2;
          struct Object {};
          struct A_1 {};
          struct Environment_2 {
            int32_t t_11{};
          };
          void initialize_3(::BareRuby::aot::A_1*);
          ::BareRuby::aot::A_1* new_4(::BareRuby::aot::A_1*);
          int32_t m_5(::BareRuby::aot::A_1*, int32_t, ::BareRuby::Proc);
          int32_t m_6(int32_t, ::BareRuby::Proc);
          ::BareRuby::Proc keep_7(::BareRuby::aot::Object*, ::BareRuby::Proc);
          int32_t block_8(int32_t);
          int32_t block_9(::BareRuby::aot::Environment_2*, int32_t);
          int32_t block_10(int32_t);
          void initialize_3(::BareRuby::aot::A_1* self_12) {
          }
          ::BareRuby::aot::A_1* new_4(::BareRuby::aot::A_1* region_13) {
            *region_13 = ::BareRuby::aot::A_1{};
            ::BareRuby::aot::initialize_3(region_13);
            return region_13;
          }
          int32_t m_5(::BareRuby::aot::A_1* self_14, int32_t n_15, ::BareRuby::Proc block_16) {
            if (block_16.literal != 0) {
              return ((block_16.literal != 0 ? static_cast<void>(0) : std::terminate()), (block_16.literal == 1 ? \
          ::BareRuby::aot::block_8(n_15) : block_16.literal == 2 ? \
          ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_16.environment), n_15) : \
          ::BareRuby::aot::block_10(n_15)));
            } else {
              return -1;
            }
          }
          int32_t m_6(int32_t n_17, ::BareRuby::Proc block_18) {
            if (block_18.literal != 0) {
              return ::BareRuby::Integer::plus(((block_18.literal != 0 ? static_cast<void>(0) : std::terminate()), \
          (block_18.literal == 1 ? ::BareRuby::aot::block_8(n_17) : \
          ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_18.environment), n_17))), 100);
            } else {
              return -2;
            }
          }
          ::BareRuby::Proc keep_7(::BareRuby::aot::Object* self_19, ::BareRuby::Proc b_20) {
            return b_20;
          }
          int32_t block_8(int32_t x_21) {
            return ::BareRuby::Integer::plus(x_21, 5);
          }
          int32_t block_9(::BareRuby::aot::Environment_2* environment_22, int32_t x_23) {
            int32_t arg_24{};
            int32_t arg_25{};
            environment_22->t_11 = (arg_24 = environment_22->t_11, arg_25 = x_23, ::BareRuby::Integer::plus(arg_24, \
          arg_25));
            return environment_22->t_11;
          }
          int32_t block_10(int32_t x_26) {
            return 0;
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_27{&main_object};
              int32_t i_28{};
              ::BareRuby::aot::A_1* a_29{};
              ::BareRuby::Proc k_30{};
              ::BareRuby::aot::A_1* arg_33{};
              int32_t arg_34{};
              ::BareRuby::aot::A_1* arg_35{};
              ::BareRuby::Proc arg_36{};
              ::BareRuby::Nilable<int32_t> left_37{};
              ::BareRuby::aot::Environment_2 region_31{};
              ::BareRuby::aot::A_1 region_32{};
              region_31 = ::BareRuby::aot::Environment_2{};
              region_31.t_11 = 1;
              i_28 = 0;
              while (::BareRuby::Integer::less(i_28, 2)) {
                a_29 = ::BareRuby::aot::new_4(&region_32);
                if (::BareRuby::Integer::less(0, i_28)) {
                  a_29 = nullptr;
                }
                k_30 = ::BareRuby::aot::keep_7(self_27, ::BareRuby::Proc{1, nullptr});
                if (::BareRuby::Integer::less(i_28, 1)) {
                  k_30 = ::BareRuby::Proc{};
                }
                ::BareRuby::Kernel::show((arg_33 = a_29, arg_34 = ::BareRuby::Integer::plus(i_28, 1), (arg_33 != \
          nullptr ? ::BareRuby::aot::m_5(arg_33, arg_34, ::BareRuby::Proc{2, &region_31}) : \
          ::BareRuby::aot::m_6(arg_34, ::BareRuby::Proc{2, &region_31}))));
                ::BareRuby::Kernel::show((arg_35 = a_29, arg_36 = k_30, (arg_35 != nullptr ? \
          ::BareRuby::aot::m_5(arg_35, 3, arg_36) : ::BareRuby::aot::m_6(3, arg_36))));
                i_28 = ::BareRuby::Integer::plus(i_28, 1);
              }
              ::BareRuby::Kernel::show(((left_37 = (a_29 != nullptr ? ::BareRuby::Nilable<int32_t>{true, \
          ::BareRuby::aot::m_5(a_29, 4, ::BareRuby::Proc{3, nullptr})} : ::BareRuby::Nilable<int32_t>{})).present ? \
          left_37.value : 9));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n-1\n104\n108\n9\n") }
      end

      context "with blocks that create instances and arrays" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Array
            def length = Primitive.array_length
          end
          class P
            def initialize(n)
              @n = n
            end
            def n = @n
          end
          def make(n) = block_given? ? yield(n) : P.new(0)
          def list(n) = block_given? ? yield(n) : [0]
          def again(n)
            yield n if block_given?
            nil
          end
          show(make(5) { |x| P.new(x + 1) }.n)
          q = nil
          again(3) do |x|
            again(4) do |y|
              q = P.new(x + y)
              nil
            end
          end
          show(q ? q.n : 0)
          a = list(8) { |x| [x, x, x] }
          show(a.length)
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "array.hpp"
          #include "proc.hpp"
          #include "moving.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct P_1;
          struct Environment_2;
          struct Environment_3;
          struct Object {};
          struct P_1 {
            ::BareRuby::Nilable<int32_t> n{};
          };
          struct Environment_2 {
            ::BareRuby::aot::Object* self_15{};
            ::BareRuby::aot::P_1* q_16{};
            ::BareRuby::aot::P_1* region_17{};
            ::BareRuby::aot::P_1* region_18{};
          };
          struct Environment_3 {
            int32_t x_19{};
            ::BareRuby::aot::Environment_2* outer{};
          };
          ::BareRuby::aot::P_1* new_4(::BareRuby::aot::P_1*, int32_t);
          int32_t length_5(::BareRuby::Array<int32_t>*);
          int32_t initialize_6(::BareRuby::aot::P_1*, int32_t);
          ::BareRuby::Nilable<int32_t> n_7(::BareRuby::aot::P_1*);
          ::BareRuby::aot::P_1* make_8(::BareRuby::aot::Object*, ::BareRuby::aot::P_1*, ::BareRuby::aot::P_1*, \
          int32_t, ::BareRuby::Proc);
          ::BareRuby::Array<int32_t>* list_9(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 1>*, \
          ::BareRuby::ArrayRegion<int32_t, 3>*, int32_t, ::BareRuby::Proc);
          void again_10(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          ::BareRuby::aot::P_1* block_11(::BareRuby::aot::P_1*, int32_t);
          ::BareRuby::Array<int32_t>* block_12(::BareRuby::ArrayRegion<int32_t, 3>*, int32_t);
          void block_13(::BareRuby::aot::Environment_2*, int32_t);
          void block_14(::BareRuby::aot::Environment_3*, int32_t);
          ::BareRuby::aot::P_1* new_4(::BareRuby::aot::P_1* region_20, int32_t forwarded_21) {
            *region_20 = ::BareRuby::aot::P_1{};
            ::BareRuby::aot::initialize_6(region_20, forwarded_21);
            return region_20;
          }
          int32_t length_5(::BareRuby::Array<int32_t>* self_22) {
            return self_22->length;
          }
          int32_t initialize_6(::BareRuby::aot::P_1* self_23, int32_t n_24) {
            return (self_23->n = ::BareRuby::Nilable<int32_t>{true, n_24}).value;
          }
          ::BareRuby::Nilable<int32_t> n_7(::BareRuby::aot::P_1* self_25) {
            return self_25->n;
          }
          ::BareRuby::aot::P_1* make_8(::BareRuby::aot::Object* self_26, ::BareRuby::aot::P_1* region_27, \
          ::BareRuby::aot::P_1* region_28, int32_t n_29, ::BareRuby::Proc block_30) {
            return ::BareRuby::aot::block_11(region_28, n_29);
          }
          ::BareRuby::Array<int32_t>* list_9(::BareRuby::aot::Object* self_31, ::BareRuby::ArrayRegion<int32_t, 1>* \
          region_32, ::BareRuby::ArrayRegion<int32_t, 3>* region_33, int32_t n_34, ::BareRuby::Proc block_35) {
            return ::BareRuby::aot::block_12(region_33, n_34);
          }
          void again_10(::BareRuby::aot::Object* self_36, int32_t n_37, ::BareRuby::Proc block_38) {
            (block_38.literal == 2 ? \
          ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_2*>(block_38.environment), n_37) : \
          ::BareRuby::aot::block_14(static_cast<::BareRuby::aot::Environment_3*>(block_38.environment), n_37));
          }
          ::BareRuby::aot::P_1* block_11(::BareRuby::aot::P_1* region_39, int32_t x_40) {
            return ::BareRuby::aot::new_4(region_39, ::BareRuby::Integer::plus(x_40, 1));
          }
          ::BareRuby::Array<int32_t>* block_12(::BareRuby::ArrayRegion<int32_t, 3>* region_41, int32_t x_42) {
            int32_t arg_43{};
            int32_t arg_44{};
            int32_t arg_45{};
            return (arg_43 = x_42, arg_44 = x_42, arg_45 = x_42, region_41->assign({arg_43, arg_44, arg_45}));
          }
          void block_13(::BareRuby::aot::Environment_2* environment_46, int32_t x_47) {
            ::BareRuby::aot::Environment_3 region_48{};
            region_48 = ::BareRuby::aot::Environment_3{};
            region_48.x_19 = x_47;
            region_48.outer = environment_46;
            ::BareRuby::aot::again_10(environment_46->self_15, 4, ::BareRuby::Proc{3, &region_48});
          }
          void block_14(::BareRuby::aot::Environment_3* environment_49, int32_t y_50) {
            int32_t arg_51{};
            int32_t arg_52{};
            int32_t arg_53{};
            std::size_t choice_54{};
            arg_53 = (arg_51 = environment_49->x_19, arg_52 = y_50, ::BareRuby::Integer::plus(arg_51, arg_52));
            choice_54 = ::BareRuby::moving::unused({{environment_49->outer->region_17}, \
          {environment_49->outer->region_18}}, {environment_49->outer->q_16});
            environment_49->outer->q_16 = \
          ::BareRuby::aot::new_4(::BareRuby::moving::chosen({environment_49->outer->region_17, \
          environment_49->outer->region_18}, choice_54), arg_53);
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_55{&main_object};
              ::BareRuby::Array<int32_t>* a_56{};
              ::BareRuby::aot::P_1 region_62{};
              ::BareRuby::aot::P_1 region_63{};
              ::BareRuby::Nilable<int32_t> arg_64{};
              ::BareRuby::aot::P_1* arg_65{};
              ::BareRuby::Nilable<int32_t> arg_66{};
              ::BareRuby::aot::Environment_2 region_57{};
              ::BareRuby::aot::P_1 region_58{};
              ::BareRuby::aot::P_1 region_59{};
              ::BareRuby::ArrayRegion<int32_t, 1> region_60{};
              ::BareRuby::ArrayRegion<int32_t, 3> region_61{};
              region_57 = ::BareRuby::aot::Environment_2{};
              region_57.self_15 = self_55;
              region_57.region_17 = &region_58;
              region_57.region_18 = &region_59;
              (arg_64 = ::BareRuby::aot::n_7(::BareRuby::aot::make_8(self_55, &region_62, &region_63, 5, \
          ::BareRuby::Proc{1, nullptr})), (arg_64.present ? static_cast<void>(::BareRuby::Kernel::show(arg_64.value)) \
          : std::terminate()));
              region_57.q_16 = nullptr;
              ::BareRuby::aot::again_10(self_55, 3, ::BareRuby::Proc{2, &region_57});
              (arg_66 = (region_57.q_16 != nullptr ? (arg_65 = region_57.q_16, (arg_65 != nullptr ? \
          static_cast<void>(0) : std::terminate()), ::BareRuby::aot::n_7(arg_65)) : ::BareRuby::Nilable<int32_t>{true, \
          0}), (arg_66.present ? static_cast<void>(::BareRuby::Kernel::show(arg_66.value)) : std::terminate()));
              a_56 = ::BareRuby::aot::list_9(self_55, &region_60, &region_61, 8, ::BareRuby::Proc{4, nullptr});
              ::BareRuby::Kernel::show(::BareRuby::aot::length_5(a_56));
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n7\n3\n") }
      end

      context "with a block that calls a recursive method which returns the objects it creates" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Node
            attr_reader :value
            attr_reader :rest
            def initialize(value, rest)
              @value = value
              @rest = rest
            end
          end
          def build(count)
            return nil unless 0 < count
            Node.new(count, build(count + -1))
          end
          def again(count, &block)
            yield count
            again(count + -1, &block) if 1 < count
            nil
          end
          again(3) do |count|
            list = build(count)
            while list
              show(list.value)
              list = list.rest
            end
            nil
          end
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "moving.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Node_1;
          struct Environment_2;
          struct Object {};
          struct Node_1 : ::BareRuby::moving::Movable {
            ::BareRuby::Nilable<int32_t> value{};
            ::BareRuby::aot::Node_1* rest{};
          };
          struct Environment_2 {
            ::BareRuby::aot::Object* self_10{};
          };
          void visit_references(Node_1& object) {
            ::BareRuby::moving::visit(object.rest);
          }
          ::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
          ::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1*);
          ::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
          ::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
          ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
          void again_8(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void block_9(::BareRuby::aot::Environment_2*, int32_t);
          ::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_11, int32_t forwarded_12, \
          ::BareRuby::aot::Node_1* forwarded_13) {
            int32_t arg_14{};
            ::BareRuby::aot::Node_1* arg_15{};
            arg_14 = forwarded_12;
            arg_15 = forwarded_13;
            *region_11 = ::BareRuby::aot::Node_1{};
            ::BareRuby::aot::initialize_6(region_11, arg_14, arg_15);
            return region_11;
          }
          ::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1* self_16) {
            return self_16->value;
          }
          ::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_17) {
            return self_17->rest;
          }
          ::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_18, int32_t value_19, \
          ::BareRuby::aot::Node_1* rest_20) {
            self_18->value = ::BareRuby::Nilable<int32_t>{true, value_19};
            return (self_18->rest = rest_20);
          }
          ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_21, int32_t count_22) {
            ::BareRuby::moving::Room region_26{};
            ::BareRuby::aot::Node_1* value_23{};
            ::BareRuby::aot::Node_1* value_25{};
            int32_t arg_27{};
            ::BareRuby::aot::Node_1* arg_28{};
            ::BareRuby::aot::Node_1* received_29{};
            ::BareRuby::aot::Node_1 region_24{};
            if (::BareRuby::Integer::less(0, count_22)) {
            } else {
              value_25 = nullptr;
              ::BareRuby::moving::leave({&region_24, region_26}, value_25);
              return value_25;
            }
            arg_27 = count_22;
            received_29 = ::BareRuby::aot::build_7(self_21, ::BareRuby::Integer::plus(count_22, -1));
            if (region_26.small()) region_26.start = __builtin_alloca(region_26.grow());
            ::BareRuby::moving::receive(region_26, received_29);
            arg_28 = received_29;
            value_23 = ::BareRuby::aot::new_3(&region_24, arg_27, arg_28);
            ::BareRuby::moving::leave({&region_24, region_26}, value_23);
            return value_23;
          }
          void again_8(::BareRuby::aot::Object* self_30, int32_t count_31, ::BareRuby::Proc block_32) {
            ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_32.environment), count_31);
            if (::BareRuby::Integer::less(1, count_31)) {
              ::BareRuby::aot::again_8(self_30, ::BareRuby::Integer::plus(count_31, -1), block_32);
            }
          }
          void block_9(::BareRuby::aot::Environment_2* environment_33, int32_t count_34) {
            ::BareRuby::moving::Room region_37{};
            ::BareRuby::aot::Node_1* list_35{};
            ::BareRuby::aot::Node_1* received_36{};
            ::BareRuby::aot::Node_1* arg_38{};
            ::BareRuby::Nilable<int32_t> arg_39{};
            ::BareRuby::aot::Node_1* arg_40{};
            received_36 = ::BareRuby::aot::build_7(environment_33->self_10, count_34);
            if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
            ::BareRuby::moving::receive(region_37, received_36);
            list_35 = received_36;
            while (list_35 != nullptr) {
              (arg_39 = (arg_38 = list_35, (arg_38 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::value_4(arg_38)), (arg_39.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_39.value)) : std::terminate()));
              list_35 = (arg_40 = list_35, (arg_40 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::rest_5(arg_40));
            }
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_41{&main_object};
              ::BareRuby::aot::Environment_2 region_42{};
              region_42 = ::BareRuby::aot::Environment_2{};
              region_42.self_10 = self_41;
              ::BareRuby::aot::again_8(self_41, 3, ::BareRuby::Proc{1, &region_42});
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n2\n1\n2\n1\n1\n") }
      end

      context "with a block that uses an object that can move and expands a call on an instance of another class" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Flag
            def once = yield(5)
          end
          class Node
            attr_reader :value
            attr_reader :rest
            def initialize(value, rest)
              @value = value
              @rest = rest
            end
          end
          class Holder
            def initialize(node)
              @node = node
            end
            def again(n, &block)
              yield n
              again(n + -1, &block) if 1 < n
              nil
            end
            def print(n)
              again(n) do |v|
                Flag.new.once { |w| show(w + v) }
                node = @node
                show(node.value) if node
                nil
              end
            end
          end
          def build(count)
            return nil unless 0 < count
            Node.new(count, build(count + -1))
          end
          Holder.new(build(2)).print(2)
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "moving.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Flag_1;
          struct Holder_2;
          struct Node_3;
          struct Environment_4;
          struct Object {};
          struct Flag_1 {};
          struct Holder_2 : ::BareRuby::moving::Movable {
            ::BareRuby::aot::Node_3* node{};
          };
          struct Node_3 : ::BareRuby::moving::Movable {
            ::BareRuby::Nilable<int32_t> value{};
            ::BareRuby::aot::Node_3* rest{};
          };
          struct Environment_4 {
            ::BareRuby::aot::Holder_2* self_16{};
          };
          void visit_references(Holder_2& object) {
            ::BareRuby::moving::visit(object.node);
          }
          void visit_references(Node_3& object) {
            ::BareRuby::moving::visit(object.rest);
          }
          void initialize_5(::BareRuby::aot::Flag_1*);
          ::BareRuby::aot::Flag_1* new_6(::BareRuby::aot::Flag_1*);
          ::BareRuby::aot::Holder_2* new_7(::BareRuby::aot::Holder_2*, ::BareRuby::aot::Node_3*);
          ::BareRuby::aot::Node_3* new_8(::BareRuby::aot::Node_3*, int32_t, ::BareRuby::aot::Node_3*);
          ::BareRuby::Nilable<int32_t> value_9(::BareRuby::aot::Node_3*);
          ::BareRuby::aot::Node_3* initialize_10(::BareRuby::aot::Node_3*, int32_t, ::BareRuby::aot::Node_3*);
          ::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2*, ::BareRuby::aot::Node_3*);
          void again_12(::BareRuby::aot::Holder_2*, int32_t, ::BareRuby::Proc);
          void print_13(::BareRuby::aot::Holder_2*, int32_t);
          ::BareRuby::aot::Node_3* build_14(::BareRuby::aot::Object*, int32_t);
          void block_15(::BareRuby::aot::Environment_4*, int32_t);
          void initialize_5(::BareRuby::aot::Flag_1* self_17) {
          }
          ::BareRuby::aot::Flag_1* new_6(::BareRuby::aot::Flag_1* region_18) {
            *region_18 = ::BareRuby::aot::Flag_1{};
            ::BareRuby::aot::initialize_5(region_18);
            return region_18;
          }
          ::BareRuby::aot::Holder_2* new_7(::BareRuby::aot::Holder_2* region_19, ::BareRuby::aot::Node_3* \
          forwarded_20) {
            *region_19 = ::BareRuby::aot::Holder_2{};
            ::BareRuby::aot::initialize_11(region_19, forwarded_20);
            return region_19;
          }
          ::BareRuby::aot::Node_3* new_8(::BareRuby::aot::Node_3* region_21, int32_t forwarded_22, \
          ::BareRuby::aot::Node_3* forwarded_23) {
            int32_t arg_24{};
            ::BareRuby::aot::Node_3* arg_25{};
            arg_24 = forwarded_22;
            arg_25 = forwarded_23;
            *region_21 = ::BareRuby::aot::Node_3{};
            ::BareRuby::aot::initialize_10(region_21, arg_24, arg_25);
            return region_21;
          }
          ::BareRuby::Nilable<int32_t> value_9(::BareRuby::aot::Node_3* self_26) {
            return self_26->value;
          }
          ::BareRuby::aot::Node_3* initialize_10(::BareRuby::aot::Node_3* self_27, int32_t value_28, \
          ::BareRuby::aot::Node_3* rest_29) {
            self_27->value = ::BareRuby::Nilable<int32_t>{true, value_28};
            return (self_27->rest = rest_29);
          }
          ::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2* self_30, ::BareRuby::aot::Node_3* node_31) {
            return (self_30->node = node_31);
          }
          void again_12(::BareRuby::aot::Holder_2* self_32, int32_t n_33, ::BareRuby::Proc block_34) {
            ::BareRuby::aot::block_15(static_cast<::BareRuby::aot::Environment_4*>(block_34.environment), n_33);
            if (::BareRuby::Integer::less(1, n_33)) {
              ::BareRuby::aot::again_12(self_32, ::BareRuby::Integer::plus(n_33, -1), block_34);
            }
          }
          void print_13(::BareRuby::aot::Holder_2* self_35, int32_t n_36) {
            ::BareRuby::aot::Environment_4 region_37{};
            region_37 = ::BareRuby::aot::Environment_4{};
            region_37.self_16 = self_35;
            ::BareRuby::aot::again_12(self_35, n_36, ::BareRuby::Proc{1, &region_37});
          }
          ::BareRuby::aot::Node_3* build_14(::BareRuby::aot::Object* self_38, int32_t count_39) {
            ::BareRuby::moving::Room region_43{};
            ::BareRuby::aot::Node_3* value_40{};
            ::BareRuby::aot::Node_3* value_42{};
            int32_t arg_44{};
            ::BareRuby::aot::Node_3* arg_45{};
            ::BareRuby::aot::Node_3* received_46{};
            ::BareRuby::aot::Node_3 region_41{};
            if (::BareRuby::Integer::less(0, count_39)) {
            } else {
              value_42 = nullptr;
              ::BareRuby::moving::leave({&region_41, region_43}, value_42);
              return value_42;
            }
            arg_44 = count_39;
            received_46 = ::BareRuby::aot::build_14(self_38, ::BareRuby::Integer::plus(count_39, -1));
            if (region_43.small()) region_43.start = __builtin_alloca(region_43.grow());
            ::BareRuby::moving::receive(region_43, received_46);
            arg_45 = received_46;
            value_40 = ::BareRuby::aot::new_8(&region_41, arg_44, arg_45);
            ::BareRuby::moving::leave({&region_41, region_43}, value_40);
            return value_40;
          }
          void block_15(::BareRuby::aot::Environment_4* environment_47, int32_t v_48) {
            ::BareRuby::aot::Node_3* node_49{};
            ::BareRuby::aot::Flag_1* self_50{};
            int32_t w_51{};
            int32_t arg_53{};
            int32_t arg_54{};
            ::BareRuby::aot::Node_3* arg_55{};
            ::BareRuby::Nilable<int32_t> arg_56{};
            {
              ::BareRuby::aot::Flag_1 region_52{};
              self_50 = ::BareRuby::aot::new_6(&region_52);
              {
                w_51 = 5;
                ::BareRuby::Kernel::show((arg_53 = w_51, arg_54 = v_48, ::BareRuby::Integer::plus(arg_53, arg_54)));
              }
            }
            node_49 = environment_47->self_16->node;
            if (node_49 != nullptr) {
              (arg_56 = (arg_55 = node_49, (arg_55 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::value_9(arg_55)), (arg_56.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_56.value)) : std::terminate()));
            }
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::moving::Room region_62{};
              ::BareRuby::aot::Object* self_57{&main_object};
              ::BareRuby::aot::Holder_2* arg_59{};
              ::BareRuby::aot::Node_3* arg_60{};
              ::BareRuby::aot::Node_3* received_61{};
              ::BareRuby::aot::Holder_2 region_58{};
              received_61 = ::BareRuby::aot::build_14(self_57, 2);
              if (region_62.small()) region_62.start = __builtin_alloca(region_62.grow());
              ::BareRuby::moving::receive(region_62, received_61);
              arg_60 = received_61;
              arg_59 = ::BareRuby::aot::new_7(&region_58, arg_60);
              ::BareRuby::aot::print_13(arg_59, 2);
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n2\n6\n2\n") }
      end

      context "with a block whose loop keeps the objects it creates" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Node
            attr_reader :value
            attr_reader :rest
            def initialize(value, rest)
              @value = value
              @rest = rest
            end
          end
          def again(count, &block)
            yield count
            again(count + -1, &block) if 1 < count
            nil
          end
          again(2) do |count|
            list = nil
            index = 0
            while index < 3
              list = Node.new(index + count, list)
              index = index + 1
            end
            while list
              show(list.value)
              list = list.rest
            end
            nil
          end
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include <exception>
          #include "nilable.hpp"
          #include "proc.hpp"
          #include "moving.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Node_1;
          struct Environment_2;
          struct Object {};
          struct Node_1 : ::BareRuby::moving::Movable {
            ::BareRuby::Nilable<int32_t> value{};
            ::BareRuby::aot::Node_1* rest{};
          };
          struct Environment_2 {
            ::BareRuby::aot::Object* self_9{};
          };
          void visit_references(Node_1& object) {
            ::BareRuby::moving::visit(object.rest);
          }
          ::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
          ::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1*);
          ::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
          ::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
          void again_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          void block_8(::BareRuby::aot::Environment_2*, int32_t);
          ::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_10, int32_t forwarded_11, \
          ::BareRuby::aot::Node_1* forwarded_12) {
            int32_t arg_13{};
            ::BareRuby::aot::Node_1* arg_14{};
            arg_13 = forwarded_11;
            arg_14 = forwarded_12;
            *region_10 = ::BareRuby::aot::Node_1{};
            ::BareRuby::aot::initialize_6(region_10, arg_13, arg_14);
            return region_10;
          }
          ::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1* self_15) {
            return self_15->value;
          }
          ::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_16) {
            return self_16->rest;
          }
          ::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_17, int32_t value_18, \
          ::BareRuby::aot::Node_1* rest_19) {
            self_17->value = ::BareRuby::Nilable<int32_t>{true, value_18};
            return (self_17->rest = rest_19);
          }
          void again_7(::BareRuby::aot::Object* self_20, int32_t count_21, ::BareRuby::Proc block_22) {
            ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_2*>(block_22.environment), count_21);
            if (::BareRuby::Integer::less(1, count_21)) {
              ::BareRuby::aot::again_7(self_20, ::BareRuby::Integer::plus(count_21, -1), block_22);
            }
          }
          void block_8(::BareRuby::aot::Environment_2* environment_23, int32_t count_24) {
            ::BareRuby::moving::Room region_32{};
            ::BareRuby::aot::Node_1* list_25{};
            int32_t index_26{};
            int32_t arg_28{};
            int32_t arg_29{};
            int32_t arg_30{};
            ::BareRuby::aot::Node_1* arg_31{};
            ::BareRuby::aot::Node_1* arg_33{};
            ::BareRuby::Nilable<int32_t> arg_34{};
            ::BareRuby::aot::Node_1* arg_35{};
            list_25 = nullptr;
            index_26 = 0;
            while (::BareRuby::Integer::less(index_26, 3)) {
              ::BareRuby::aot::Node_1 region_27{};
              list_25 = (arg_30 = (arg_28 = index_26, arg_29 = count_24, ::BareRuby::Integer::plus(arg_28, arg_29)), \
          arg_31 = list_25, ::BareRuby::aot::new_3(&region_27, arg_30, arg_31));
              index_26 = ::BareRuby::Integer::plus(index_26, 1);
              ::BareRuby::moving::leave({region_32, &region_27}, list_25);
              if (region_32.small()) region_32.start = __builtin_alloca(region_32.grow());
              ::BareRuby::moving::receive(region_32, list_25);
            }
            while (list_25 != nullptr) {
              (arg_34 = (arg_33 = list_25, (arg_33 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::value_4(arg_33)), (arg_34.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_34.value)) : std::terminate()));
              list_25 = (arg_35 = list_25, (arg_35 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::rest_5(arg_35));
            }
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_36{&main_object};
              ::BareRuby::aot::Environment_2 region_37{};
              region_37 = ::BareRuby::aot::Environment_2{};
              region_37.self_9 = self_36;
              ::BareRuby::aot::again_7(self_36, 2, ::BareRuby::Proc{1, &region_37});
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n3\n2\n3\n2\n1\n") }
      end

      context "with blocks that raise and rescue exceptions" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Exception
            def initialize = nil
          end
          class StandardError < Exception
          end
          class Foo < StandardError
          end
          def keep(&b) = b
          def guard(n)
            return 0 unless block_given?
            begin
              yield(n) + 1
            rescue Foo
              n + 100
            end
          end
          t = 1
          show(guard(1) { |x| Primitive.raise_exception(Foo) if x < 2; x })
          show(guard(5) { |x| t = 50; Primitive.raise_exception(Foo) })
          show(t)
          r = guard(7) do |x|
            Primitive.raise_exception(Foo) if x < 9
            1
          rescue Foo
            x + t
          end
          show(r)
          k = keep { 1 }
          k = keep { Primitive.raise_exception(Foo) } if 9 < t
          show(guard(3, &k))
        RUBY

        let(:expected_text) { <<~CPP }
          #include <cstdint>
          #include "nilable.hpp"
          #include "exception.hpp"
          #include "proc.hpp"
          #include "main.native.hpp"

          namespace BareRuby::aot {
          struct Foo_1;
          struct Environment_2;
          struct Object {};
          struct Foo_1 {};
          struct Environment_2 {
            int32_t t_14{};
          };
          void initialize_3(::BareRuby::aot::Foo_1*);
          ::BareRuby::Proc keep_4(::BareRuby::aot::Object*, ::BareRuby::Proc);
          ::BareRuby::Proc keep_5(::BareRuby::aot::Object*, ::BareRuby::Proc);
          int32_t guard_6(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t guard_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t guard_8(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
          int32_t block_9();
          [[noreturn]] void block_10();
          int32_t block_11(int32_t);
          int32_t block_12(::BareRuby::aot::Environment_2*, int32_t);
          [[noreturn]] void block_13(::BareRuby::aot::Environment_2*, int32_t);
          void initialize_3(::BareRuby::aot::Foo_1* self_15) {
          }
          ::BareRuby::Proc keep_4(::BareRuby::aot::Object* self_16, ::BareRuby::Proc b_17) {
            return b_17;
          }
          ::BareRuby::Proc keep_5(::BareRuby::aot::Object* self_18, ::BareRuby::Proc b_19) {
            return b_19;
          }
          int32_t guard_6(::BareRuby::aot::Object* self_20, int32_t n_21, ::BareRuby::Proc block_22) {
            int32_t value_25{};
            {
              const std::size_t top_26 = ::BareRuby::exception_top;
              try {
                return ::BareRuby::Integer::plus((block_22.literal == 4 ? ::BareRuby::aot::block_9() : \
          (::BareRuby::aot::block_10(), int32_t{})), 1);
              } catch (::BareRuby::aot::Foo_1* exception_23) {
                ::BareRuby::Handling handling_24{exception_23};
                value_25 = ::BareRuby::Integer::plus(n_21, 100);
                ::BareRuby::exception_top = top_26;
                return value_25;
              }
            }
          }
          int32_t guard_7(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
            int32_t value_32{};
            {
              const std::size_t top_33 = ::BareRuby::exception_top;
              try {
                return ::BareRuby::Integer::plus((block_29.literal == 1 ? ::BareRuby::aot::block_11(n_28) : \
          ::BareRuby::aot::block_12(static_cast<::BareRuby::aot::Environment_2*>(block_29.environment), n_28)), 1);
              } catch (::BareRuby::aot::Foo_1* exception_30) {
                ::BareRuby::Handling handling_31{exception_30};
                value_32 = ::BareRuby::Integer::plus(n_28, 100);
                ::BareRuby::exception_top = top_33;
                return value_32;
              }
            }
          }
          int32_t guard_8(::BareRuby::aot::Object* self_34, int32_t n_35, ::BareRuby::Proc block_36) {
            int32_t value_39{};
            {
              const std::size_t top_40 = ::BareRuby::exception_top;
              try {
                ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_2*>(block_36.environment), n_35);
              } catch (::BareRuby::aot::Foo_1* exception_37) {
                ::BareRuby::Handling handling_38{exception_37};
                value_39 = ::BareRuby::Integer::plus(n_35, 100);
                ::BareRuby::exception_top = top_40;
                return value_39;
              }
            }
          }
          int32_t block_9() {
            return 1;
          }
          [[noreturn]] void block_10() {
            ::BareRuby::aot::Foo_1* region_41 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_3(region_41);
            throw region_41;
          }
          int32_t block_11(int32_t x_42) {
            if (::BareRuby::Integer::less(x_42, 2)) {
              ::BareRuby::aot::Foo_1* region_43 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_3(region_43);
              throw region_43;
            }
            return x_42;
          }
          int32_t block_12(::BareRuby::aot::Environment_2* environment_44, int32_t x_45) {
            int32_t value_49{};
            int32_t arg_50{};
            int32_t arg_51{};
            {
              const std::size_t top_52 = ::BareRuby::exception_top;
              try {
                if (::BareRuby::Integer::less(x_45, 9)) {
                  ::BareRuby::aot::Foo_1* region_46 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
                  if (::BareRuby::handled != nullptr) std::terminate();
                  ::BareRuby::aot::initialize_3(region_46);
                  throw region_46;
                }
                return 1;
              } catch (::BareRuby::aot::Foo_1* exception_47) {
                ::BareRuby::Handling handling_48{exception_47};
                value_49 = (arg_50 = x_45, arg_51 = environment_44->t_14, ::BareRuby::Integer::plus(arg_50, arg_51));
                ::BareRuby::exception_top = top_52;
                return value_49;
              }
            }
          }
          [[noreturn]] void block_13(::BareRuby::aot::Environment_2* environment_53, int32_t x_54) {
            ::BareRuby::aot::Foo_1* region_55 = ::BareRuby::allocate_exception<::BareRuby::aot::Foo_1>();
            environment_53->t_14 = 50;
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_3(region_55);
            throw region_55;
          }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            try {
              {
                ::BareRuby::aot::Object* self_56{&main_object};
                int32_t r_57{};
                ::BareRuby::Proc k_58{};
                ::BareRuby::aot::Environment_2 region_59{};
                region_59 = ::BareRuby::aot::Environment_2{};
                region_59.t_14 = 1;
                ::BareRuby::Kernel::show(::BareRuby::aot::guard_7(self_56, 1, ::BareRuby::Proc{1, nullptr}));
                ::BareRuby::Kernel::show(::BareRuby::aot::guard_8(self_56, 5, ::BareRuby::Proc{2, &region_59}));
                ::BareRuby::Kernel::show(region_59.t_14);
                r_57 = ::BareRuby::aot::guard_7(self_56, 7, ::BareRuby::Proc{3, &region_59});
                ::BareRuby::Kernel::show(r_57);
                k_58 = ::BareRuby::aot::keep_4(self_56, ::BareRuby::Proc{4, nullptr});
                if (::BareRuby::Integer::less(9, region_59.t_14)) {
                  k_58 = ::BareRuby::aot::keep_5(self_56, ::BareRuby::Proc{5, nullptr});
                }
                ::BareRuby::Kernel::show(::BareRuby::aot::guard_6(self_56, 3, k_58));
              }
            } catch (...) {
              std::terminate();
            }
          }
        CPP

        it { expect(files.fetch("main.cpp")).to eq(expected_text) }
        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("101\n105\n50\n58\n103\n") }
      end
    end

    context "with a loop that keeps one of the objects it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Reading
          attr_reader :value
          def initialize(value)
            @value = value
          end
        end
        def at(i) = i < 2 ? i : 11 - i
        i = 0
        max = nil
        while i < 5
          reading = Reading.new(at(i))
          if max
            max = reading if max.value < reading.value
          else
            max = reading
          end
          i += 1
        end
        show(max.value) if max
      RUBY

      let(:moving_text) { <<~CPP }
        #pragma once
        #include <cstddef>
        #include <cstdint>
        #include <cstring>
        #include <exception>
        #include <initializer_list>
        #include <type_traits>
        namespace BareRuby::moving {
        struct Room;
        struct Region {
          const void* start;
          std::size_t size;
          template <typename T>
          Region(const T* region) : start{region}, size{sizeof(T)} {}
          Region(const Room& room);
          bool contains(const void* object) const {
            return reinterpret_cast<std::uintptr_t>(object) - reinterpret_cast<std::uintptr_t>(start) < size;
          }
        };
        inline bool used(std::initializer_list<Region> regions, std::initializer_list<const void*> objects) {
          for (const Region& region : regions)
            for (const void* object : objects)
              if (region.contains(object)) return true;
          return false;
        }
        inline std::size_t unused(std::initializer_list<std::initializer_list<Region>> candidates,
                                  std::initializer_list<const void*> objects) {
          std::size_t choice = 0;
          for (const std::initializer_list<Region>& regions : candidates) {
            if (!used(regions, objects)) return choice;
            choice++;
          }
          std::terminate();
        }
        template <typename T>
        T* chosen(std::initializer_list<T*> regions, std::size_t choice) {
          return regions.begin()[choice];
        }
        struct Record;
        struct Movable {
          Record* record{};
        };
        enum class Step { visit, copy, finish };
        struct Record {
          Record* next;
          void* object;
          void* place;
          std::size_t size;
          void (*run)(Record& record, Step step);
        };
        struct Moving {
          std::initializer_list<Region> regions{};
          bool collecting{};
          Record* first{};
          Record* last{};
          std::size_t size{};
          std::size_t start{};
        };
        inline Moving current{};
        alignas(std::max_align_t) inline unsigned char reverse_stack[65536];
        inline std::size_t reverse_top = 0;
        struct Room {
          void* start{};
          std::size_t size{};
          std::size_t capacity{};
          bool small() const { return current.size > capacity; }
          std::size_t grow() { return capacity = current.size > 2 * capacity ? current.size : 2 * capacity; }
        };
        inline Region::Region(const Room& room) : start{room.start}, size{room.size} {}
        inline std::size_t aligned(std::size_t size) {
          return (size + alignof(std::max_align_t) - 1) / alignof(std::max_align_t) * alignof(std::max_align_t);
        }
        inline void* reserve(std::size_t size) {
          if (aligned(size) > sizeof(reverse_stack) - reverse_top) std::terminate();
          void* start = &reverse_stack[reverse_top];
          reverse_top += aligned(size);
          return start;
        }
        template <typename T>
        std::size_t object_size(const T&) {
          return sizeof(T);
        }
        template <typename T>
        void* copy_object(const T& object, void* place) {
          return std::memcpy(place, &object, sizeof(T));
        }
        template <typename T>
        void run(Record& record, Step step) {
          T& object = *static_cast<T*>(record.object);
          if (step == Step::visit) visit_references(object);
          if (step == Step::copy) record.object = copy_object(object, record.place);
          if (step == Step::finish) static_cast<Movable&>(object).record = nullptr;
        }
        template <typename T>
        Record* add_record(T* object) {
          std::size_t size = used(current.regions, {object}) ? object_size(*object) : 0;
          auto* record = static_cast<Record*>(reserve(sizeof(Record)));
          *record = {nullptr, object, object, size, run<T>};
          (current.last != nullptr ? current.last->next : current.first) = record;
          return current.last = record;
        }
        template <typename T>
        void visit(T&) {}
        template <typename T>
        void visit(T*& reference) {
          if constexpr (std::is_base_of_v<Movable, T>) {
            if (reference == nullptr) return;
            Record*& record = static_cast<Movable&>(*reference).record;
            if (!current.collecting) {
              if (record != nullptr) reference = static_cast<T*>(record->place);
            } else if (record == nullptr) {
              record = add_record(reference);
            }
          }
        }
        inline void run_all(Step step) {
          for (Record* record = current.first; record != nullptr; record = record->next)
            if (step != Step::copy || record->size != 0) record->run(*record, step);
        }
        template <typename... Roots>
        void copy_all(Roots&... roots) {
          run_all(Step::copy);
          run_all(Step::visit);
          (visit(roots), ...);
        }
        template <typename... Roots>
        void leave(std::initializer_list<Region> regions, Roots&&... roots) {
          current = {regions, true, nullptr, nullptr, 0, reverse_top};
          (visit(roots), ...);
          run_all(Step::visit);
          current.collecting = false;
          for (Record* record = current.first; record != nullptr; record = record->next) {
            if (record->size == 0) continue;
            record->place = reserve(record->size);
            current.size += aligned(record->size);
          }
          copy_all(roots...);
        }
        template <typename... Roots>
        void receive(Room& room, Roots&&... roots) {
          auto* place = static_cast<unsigned char*>(room.start);
          for (Record* record = current.first; record != nullptr; record = record->next) {
            if (record->size == 0) continue;
            record->place = place;
            place += aligned(record->size);
          }
          copy_all(roots...);
          run_all(Step::finish);
          room.size = current.size;
          reverse_top = current.start;
          current = {};
        }
        }
      CPP

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Reading_1;
        struct Object {};
        struct Reading_1 {
          ::BareRuby::Nilable<int32_t> value{};
        };
        ::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1*, int32_t);
        ::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1*);
        int32_t initialize_4(::BareRuby::aot::Reading_1*, int32_t);
        int32_t at_5(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1* region_6, int32_t forwarded_7) {
          *region_6 = ::BareRuby::aot::Reading_1{};
          ::BareRuby::aot::initialize_4(region_6, forwarded_7);
          return region_6;
        }
        ::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1* self_8) {
          return self_8->value;
        }
        int32_t initialize_4(::BareRuby::aot::Reading_1* self_9, int32_t value_10) {
          return (self_9->value = ::BareRuby::Nilable<int32_t>{true, value_10}).value;
        }
        int32_t at_5(::BareRuby::aot::Object* self_11, int32_t i_12) {
          if (::BareRuby::Integer::less(i_12, 2)) {
            return i_12;
          } else {
            return ::BareRuby::Integer::minus(11, i_12);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            int32_t i_14{};
            ::BareRuby::aot::Reading_1* max_15{};
            ::BareRuby::aot::Reading_1* reading_16{};
            int32_t arg_19{};
            std::size_t choice_20{};
            ::BareRuby::aot::Reading_1* arg_21{};
            ::BareRuby::Nilable<int32_t> arg_22{};
            ::BareRuby::Nilable<int32_t> arg_23{};
            ::BareRuby::aot::Reading_1* arg_24{};
            ::BareRuby::Nilable<int32_t> arg_25{};
            ::BareRuby::aot::Reading_1 region_17{};
            ::BareRuby::aot::Reading_1 region_18{};
            i_14 = 0;
            max_15 = nullptr;
            while (::BareRuby::Integer::less(i_14, 5)) {
              arg_19 = ::BareRuby::aot::at_5(self_13, i_14);
              choice_20 = ::BareRuby::moving::unused({{&region_17}, {&region_18}}, {max_15});
              reading_16 = ::BareRuby::aot::new_2(::BareRuby::moving::chosen({&region_17, &region_18}, choice_20), \
        arg_19);
              if (max_15 != nullptr) {
                if ((arg_22 = (arg_21 = max_15, (arg_21 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_3(arg_21)), arg_23 = ::BareRuby::aot::value_3(reading_16), (arg_22.present ? \
        static_cast<void>(0) : std::terminate()), (arg_23.present ? ::BareRuby::Integer::less(arg_22.value, \
        arg_23.value) : (std::terminate(), bool{})))) {
                  max_15 = reading_16;
                }
              } else {
                max_15 = reading_16;
              }
              i_14 = ::BareRuby::Integer::plus(i_14, 1);
            }
            if (max_15 != nullptr) {
              (arg_25 = (arg_24 = max_15, (arg_24 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_3(arg_24)), (arg_25.present ? static_cast<void>(::BareRuby::Object::show(arg_25.value)) \
        : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("moving.hpp")).to eq(moving_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("9\n") }
    end

    context "with a loop in a method that keeps objects in the instance variables of its receiver" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Unit
          attr_reader :scale
          def initialize(scale)
            @scale = scale
          end
        end
        class Reading
          attr_reader :unit
          def initialize(scale)
            @unit = Unit.new(scale)
          end
        end
        class Sensor
          attr_reader :first, :last
          def poll(count)
            i = 0
            while i < count
              reading = Reading.new(i)
              @first = reading if i < 1
              @last = reading
              i += 1
            end
          end
        end
        sensor = Sensor.new
        sensor.poll(4)
        first = sensor.first
        last = sensor.last
        show(first.unit.scale) if first
        show(last.unit.scale) if last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Sensor_1;
        struct Reading_2;
        struct Unit_3;
        struct Object {};
        struct Sensor_1 {
          ::BareRuby::aot::Reading_2* first{};
          ::BareRuby::aot::Reading_2* last{};
        };
        struct Reading_2 {
          ::BareRuby::aot::Unit_3* unit{};
        };
        struct Unit_3 {
          ::BareRuby::Nilable<int32_t> scale{};
        };
        void initialize_4(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3*);
        int32_t initialize_9(::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2*);
        ::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1*);
        void poll_14(::BareRuby::aot::Sensor_1*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, \
        ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, \
        ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, \
        ::BareRuby::aot::Unit_3*, int32_t);
        void initialize_4(::BareRuby::aot::Sensor_1* self_15) {
        }
        ::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1* region_16) {
          *region_16 = ::BareRuby::aot::Sensor_1{};
          ::BareRuby::aot::initialize_4(region_16);
          return region_16;
        }
        ::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2* region_17, ::BareRuby::aot::Unit_3* region_18, \
        int32_t forwarded_19) {
          *region_17 = ::BareRuby::aot::Reading_2{};
          ::BareRuby::aot::initialize_11(region_17, region_18, forwarded_19);
          return region_17;
        }
        ::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3* region_20, int32_t forwarded_21) {
          *region_20 = ::BareRuby::aot::Unit_3{};
          ::BareRuby::aot::initialize_9(region_20, forwarded_21);
          return region_20;
        }
        ::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3* self_22) {
          return self_22->scale;
        }
        int32_t initialize_9(::BareRuby::aot::Unit_3* self_23, int32_t scale_24) {
          return (self_23->scale = ::BareRuby::Nilable<int32_t>{true, scale_24}).value;
        }
        ::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2* self_25) {
          return self_25->unit;
        }
        ::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2* self_26, ::BareRuby::aot::Unit_3* \
        region_27, int32_t scale_28) {
          return (self_26->unit = ::BareRuby::aot::new_7(region_27, scale_28));
        }
        ::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1* self_29) {
          return self_29->first;
        }
        ::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1* self_30) {
          return self_30->last;
        }
        void poll_14(::BareRuby::aot::Sensor_1* self_31, ::BareRuby::aot::Reading_2* region_32, \
        ::BareRuby::aot::Reading_2* region_33, ::BareRuby::aot::Reading_2* region_34, ::BareRuby::aot::Reading_2* \
        region_35, ::BareRuby::aot::Reading_2* region_36, ::BareRuby::aot::Unit_3* region_37, ::BareRuby::aot::Unit_3* \
        region_38, ::BareRuby::aot::Unit_3* region_39, ::BareRuby::aot::Unit_3* region_40, ::BareRuby::aot::Unit_3* \
        region_41, int32_t count_42) {
          int32_t i_43{};
          ::BareRuby::aot::Reading_2* reading_44{};
          int32_t arg_45{};
          int32_t arg_46{};
          int32_t arg_47{};
          std::size_t choice_48{};
          i_43 = 0;
          while ((arg_45 = i_43, arg_46 = count_42, ::BareRuby::Integer::less(arg_45, arg_46))) {
            arg_47 = i_43;
            choice_48 = ::BareRuby::moving::unused({{region_32, region_37}, {region_33, region_38}, {region_34, \
        region_39}, {region_35, region_40}, {region_36, region_41}}, {self_31->first, self_31->last, (self_31->first \
        != nullptr ? self_31->first->unit : nullptr), (self_31->last != nullptr ? self_31->last->unit : nullptr)});
            reading_44 = ::BareRuby::aot::new_6(::BareRuby::moving::chosen({region_32, region_33, region_34, \
        region_35, region_36}, choice_48), ::BareRuby::moving::chosen({region_37, region_38, region_39, region_40, \
        region_41}, choice_48), arg_47);
            if (::BareRuby::Integer::less(i_43, 1)) {
              self_31->first = reading_44;
            }
            self_31->last = reading_44;
            i_43 = ::BareRuby::Integer::plus(i_43, 1);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_49{&main_object};
            ::BareRuby::aot::Sensor_1* sensor_50{};
            ::BareRuby::aot::Reading_2* first_51{};
            ::BareRuby::aot::Reading_2* last_52{};
            ::BareRuby::aot::Reading_2* arg_64{};
            ::BareRuby::aot::Unit_3* arg_65{};
            ::BareRuby::Nilable<int32_t> arg_66{};
            ::BareRuby::aot::Reading_2* arg_67{};
            ::BareRuby::aot::Unit_3* arg_68{};
            ::BareRuby::Nilable<int32_t> arg_69{};
            ::BareRuby::aot::Sensor_1 region_53{};
            ::BareRuby::aot::Reading_2 region_54{};
            ::BareRuby::aot::Reading_2 region_55{};
            ::BareRuby::aot::Reading_2 region_56{};
            ::BareRuby::aot::Reading_2 region_57{};
            ::BareRuby::aot::Reading_2 region_58{};
            ::BareRuby::aot::Unit_3 region_59{};
            ::BareRuby::aot::Unit_3 region_60{};
            ::BareRuby::aot::Unit_3 region_61{};
            ::BareRuby::aot::Unit_3 region_62{};
            ::BareRuby::aot::Unit_3 region_63{};
            sensor_50 = ::BareRuby::aot::new_5(&region_53);
            ::BareRuby::aot::poll_14(sensor_50, &region_54, &region_55, &region_56, &region_57, &region_58, \
        &region_59, &region_60, &region_61, &region_62, &region_63, 4);
            first_51 = ::BareRuby::aot::first_12(sensor_50);
            last_52 = ::BareRuby::aot::last_13(sensor_50);
            if (first_51 != nullptr) {
              (arg_66 = (arg_65 = (arg_64 = first_51, (arg_64 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::unit_10(arg_64)), (arg_65 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::scale_8(arg_65)), (arg_66.present ? static_cast<void>(::BareRuby::Object::show(arg_66.value)) \
        : std::terminate()));
            }
            if (last_52 != nullptr) {
              (arg_69 = (arg_68 = (arg_67 = last_52, (arg_67 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::unit_10(arg_67)), (arg_68 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::scale_8(arg_68)), (arg_69.present ? static_cast<void>(::BareRuby::Object::show(arg_69.value)) \
        : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("0\n3\n") }
    end

    context "with a loop that keeps objects behind variables that may be nil and in the elements of an array" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Item
          attr_reader :number
          def initialize(number)
            @number = number
          end
        end
        class Box
          attr_accessor :item
        end
        class Shelf
          attr_accessor :box
        end
        class Counter
          @best = nil
          def self.best = @best
          def self.best=(item)
            @best = item
          end
        end
        shelf = Shelf.new
        items = [nil, Item.new(9)]
        i = 0
        while i < 6
          item = Item.new(i)
          shelf.box = Box.new if i == 1
          box = shelf.box
          box.item = item if box && i < 3
          items[0] = item if i == 3
          Counter.best = item if i == 4
          i += 1
        end
        box = shelf.box
        kept = box.item if box
        show(kept.number) if kept
        first = items[0]
        show(first.number) if first
        best = Counter.best
        show(best.number) if best
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Shelf_1;
        struct Item_2;
        struct Box_3;
        struct Object {};
        struct Shelf_1 {
          ::BareRuby::aot::Box_3* box{};
        };
        struct Item_2 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Box_3 {
          ::BareRuby::aot::Item_2* item{};
        };
        ::BareRuby::aot::Item_2* best_19{};
        void initialize_4(::BareRuby::aot::Shelf_1*);
        void initialize_5(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1*);
        ::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2*, int32_t);
        ::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t);
        ::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t, \
        ::BareRuby::aot::Item_2*);
        ::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2*);
        int32_t initialize_12(::BareRuby::aot::Item_2*, int32_t);
        ::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3*, ::BareRuby::aot::Item_2*);
        ::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1*);
        ::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1*, ::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* best_17();
        ::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2*);
        void initialize_4(::BareRuby::aot::Shelf_1* self_20) {
        }
        void initialize_5(::BareRuby::aot::Box_3* self_21) {
        }
        ::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1* region_22) {
          *region_22 = ::BareRuby::aot::Shelf_1{};
          ::BareRuby::aot::initialize_4(region_22);
          return region_22;
        }
        ::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2* region_23, int32_t forwarded_24) {
          *region_23 = ::BareRuby::aot::Item_2{};
          ::BareRuby::aot::initialize_12(region_23, forwarded_24);
          return region_23;
        }
        ::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3* region_25) {
          *region_25 = ::BareRuby::aot::Box_3{};
          ::BareRuby::aot::initialize_5(region_25);
          return region_25;
        }
        ::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_26, int32_t index_27) {
          ::BareRuby::aot::Item_2** element_28{};
          return (element_28 = self_26->at(index_27), element_28 != nullptr ? *element_28 : nullptr);
        }
        ::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_29, int32_t index_30, \
        ::BareRuby::aot::Item_2* value_31) {
          int32_t arg_32{};
          ::BareRuby::aot::Item_2* arg_33{};
          ::BareRuby::aot::Item_2** element_34{};
          return (arg_32 = index_30, arg_33 = value_31, element_34 = self_29->at(arg_32), (element_34 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_34 = arg_33, arg_33);
        }
        ::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2* self_35) {
          return self_35->number;
        }
        int32_t initialize_12(::BareRuby::aot::Item_2* self_36, int32_t number_37) {
          return (self_36->number = ::BareRuby::Nilable<int32_t>{true, number_37}).value;
        }
        ::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3* self_38) {
          return self_38->item;
        }
        ::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3* self_39, ::BareRuby::aot::Item_2* forwarded_40) {
          return (self_39->item = forwarded_40);
        }
        ::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1* self_41) {
          return self_41->box;
        }
        ::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1* self_42, ::BareRuby::aot::Box_3* forwarded_43) {
          return (self_42->box = forwarded_43);
        }
        ::BareRuby::aot::Item_2* best_17() {
          return best_19;
        }
        ::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2* item_44) {
          return (best_19 = item_44);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::Item_2 region_45{};
          ::BareRuby::aot::Item_2 region_46{};
          ::BareRuby::aot::Item_2 region_47{};
          ::BareRuby::aot::Item_2 region_48{};
          ::BareRuby::aot::Item_2 region_49{};
          ::BareRuby::aot::Item_2 region_50{};
          {
            ::BareRuby::aot::Object* self_51{&main_object};
            ::BareRuby::aot::Shelf_1* shelf_52{};
            ::BareRuby::Array<::BareRuby::aot::Item_2*>* items_53{};
            int32_t i_54{};
            ::BareRuby::aot::Item_2* item_55{};
            ::BareRuby::aot::Box_3* box_56{};
            ::BareRuby::aot::Item_2* kept_57{};
            ::BareRuby::aot::Item_2* first_58{};
            ::BareRuby::aot::Item_2* best_59{};
            int32_t arg_65{};
            std::size_t choice_66{};
            ::BareRuby::aot::Shelf_1* arg_67{};
            ::BareRuby::aot::Box_3* arg_68{};
            std::size_t choice_69{};
            ::BareRuby::aot::Box_3* arg_70{};
            ::BareRuby::aot::Item_2* arg_71{};
            ::BareRuby::Array<::BareRuby::aot::Item_2*>* arg_72{};
            ::BareRuby::aot::Item_2* arg_73{};
            ::BareRuby::aot::Box_3* arg_74{};
            ::BareRuby::aot::Item_2* arg_75{};
            ::BareRuby::Nilable<int32_t> arg_76{};
            ::BareRuby::aot::Item_2* arg_77{};
            ::BareRuby::Nilable<int32_t> arg_78{};
            ::BareRuby::aot::Item_2* arg_79{};
            ::BareRuby::Nilable<int32_t> arg_80{};
            ::BareRuby::aot::Shelf_1 region_60{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Item_2*, 2> region_61{};
            ::BareRuby::aot::Item_2 region_62{};
            ::BareRuby::aot::Box_3 region_63{};
            ::BareRuby::aot::Box_3 region_64{};
            {
              ::BareRuby::aot::best_19 = nullptr;
            }
            shelf_52 = ::BareRuby::aot::new_6(&region_60);
            items_53 = region_61.assign({nullptr, ::BareRuby::aot::new_7(&region_62, 9)});
            i_54 = 0;
            while (::BareRuby::Integer::less(i_54, 6)) {
              arg_65 = i_54;
              choice_66 = ::BareRuby::moving::unused({{&region_45}, {&region_46}, {&region_47}, {&region_48}, \
        {&region_49}, {&region_50}}, {(shelf_52 != nullptr && shelf_52->box != nullptr ? shelf_52->box->item : \
        nullptr), (items_53 != nullptr && items_53->at(0) != nullptr ? *items_53->at(0) : nullptr), (items_53 != \
        nullptr && items_53->at(1) != nullptr ? *items_53->at(1) : nullptr), kept_57, ::BareRuby::aot::best_19});
              item_55 = ::BareRuby::aot::new_7(::BareRuby::moving::chosen({&region_45, &region_46, &region_47, \
        &region_48, &region_49, &region_50}, choice_66), arg_65);
              if (::BareRuby::Integer::same(i_54, 1)) {
                arg_67 = shelf_52;
                choice_69 = ::BareRuby::moving::unused({{&region_63}, {&region_64}}, {(shelf_52 != nullptr ? \
        shelf_52->box : nullptr)});
                arg_68 = ::BareRuby::aot::new_8(::BareRuby::moving::chosen({&region_63, &region_64}, choice_69));
                ::BareRuby::aot::box_set_16(arg_67, arg_68);
              }
              box_56 = ::BareRuby::aot::box_15(shelf_52);
              if (((box_56 != nullptr ? static_cast<uint8_t>(::BareRuby::Integer::less(i_54, 3)) : 2)) == 1) {
                (arg_70 = box_56, arg_71 = item_55, (arg_70 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::item_set_14(arg_70, arg_71));
              }
              if (::BareRuby::Integer::same(i_54, 3)) {
                (arg_72 = items_53, arg_73 = item_55, ::BareRuby::aot::aset_10(arg_72, 0, arg_73));
              }
              if (::BareRuby::Integer::same(i_54, 4)) {
                ::BareRuby::aot::best_set_18(item_55);
              }
              i_54 = ::BareRuby::Integer::plus(i_54, 1);
            }
            box_56 = ::BareRuby::aot::box_15(shelf_52);
            if (box_56 != nullptr) {
              kept_57 = (arg_74 = box_56, (arg_74 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::item_13(arg_74));
            }
            if (kept_57 != nullptr) {
              (arg_76 = (arg_75 = kept_57, (arg_75 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_75)), (arg_76.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_76.value)) : std::terminate()));
            }
            first_58 = ::BareRuby::aot::aref_9(items_53, 0);
            if (first_58 != nullptr) {
              (arg_78 = (arg_77 = first_58, (arg_77 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_77)), (arg_78.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_78.value)) : std::terminate()));
            }
            best_59 = ::BareRuby::aot::best_17();
            if (best_59 != nullptr) {
              (arg_80 = (arg_79 = best_59, (arg_79 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_79)), (arg_80.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_80.value)) : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n3\n4\n") }
    end

    context "with a recursive method that returns the objects it creates" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_accessor :number, :following
          def initialize(number)
            @number = number
            @following = nil
          end
        end
        def build(count)
          return if count == 0
          node = Node.new(count)
          node.following = build(count - 1)
          node
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        show(total(build(4)))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1*, ::BareRuby::aot::Node_1*);
        void initialize_6(::BareRuby::aot::Node_1*, int32_t);
        ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
        int32_t total_8(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_9, int32_t forwarded_10) {
          *region_9 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_6(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_11) {
          return self_11->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
          return self_12->following;
        }
        ::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1* self_13, ::BareRuby::aot::Node_1* \
        forwarded_14) {
          return (self_13->following = forwarded_14);
        }
        void initialize_6(::BareRuby::aot::Node_1* self_15, int32_t number_16) {
          self_15->number = ::BareRuby::Nilable<int32_t>{true, number_16};
          self_15->following = nullptr;
        }
        ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_17, int32_t count_18) {
          ::BareRuby::moving::Room region_23{};
          ::BareRuby::aot::Node_1* node_19{};
          ::BareRuby::aot::Node_1* value_20{};
          ::BareRuby::aot::Node_1* value_22{};
          ::BareRuby::aot::Node_1* arg_24{};
          ::BareRuby::aot::Node_1* arg_25{};
          ::BareRuby::aot::Node_1* received_26{};
          ::BareRuby::aot::Node_1 region_21{};
          if (::BareRuby::Integer::same(count_18, 0)) {
            value_22 = nullptr;
            ::BareRuby::moving::leave({&region_21, region_23}, value_22);
            return value_22;
          }
          node_19 = ::BareRuby::aot::new_2(&region_21, count_18);
          arg_24 = node_19;
          received_26 = ::BareRuby::aot::build_7(self_17, ::BareRuby::Integer::minus(count_18, 1));
          if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
          ::BareRuby::moving::receive(region_23, received_26);
          arg_25 = received_26;
          ::BareRuby::aot::following_set_5(arg_24, arg_25);
          value_20 = node_19;
          ::BareRuby::moving::leave({&region_21, region_23}, value_20);
          return value_20;
        }
        int32_t total_8(::BareRuby::aot::Object* self_27, ::BareRuby::aot::Node_1* node_28) {
          int32_t sum_29{};
          int32_t arg_30{};
          ::BareRuby::aot::Node_1* arg_31{};
          ::BareRuby::Nilable<int32_t> arg_32{};
          ::BareRuby::aot::Node_1* arg_33{};
          sum_29 = 0;
          while (node_28 != nullptr) {
            sum_29 = (arg_30 = sum_29, arg_32 = (arg_31 = node_28, (arg_31 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_3(arg_31)), (arg_32.present ? ::BareRuby::Integer::plus(arg_30, \
        arg_32.value) : (std::terminate(), int32_t{})));
            node_28 = (arg_33 = node_28, (arg_33 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_33));
          }
          return sum_29;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_38{};
            ::BareRuby::aot::Object* self_34{&main_object};
            int32_t arg_35{};
            ::BareRuby::aot::Node_1* arg_36{};
            ::BareRuby::aot::Node_1* received_37{};
            received_37 = ::BareRuby::aot::build_7(self_34, 4);
            if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
            ::BareRuby::moving::receive(region_38, received_37);
            arg_36 = received_37;
            arg_35 = ::BareRuby::aot::total_8(self_34, arg_36);
            ::BareRuby::Object::show(arg_35);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n") }
    end

    context "with recursive methods that return objects that refer to one another" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Tree
          attr_accessor :number, :left, :right, :parent
          def initialize(number)
            @number = number
            @left = nil
            @right = nil
            @parent = nil
          end
        end
        def grow(depth)
          return if depth == 0
          tree = Tree.new(depth)
          left = grow(depth - 1)
          right = grow(depth - 1)
          tree.left = left
          tree.right = right
          left.parent = tree if left
          right.parent = left if right
          tree
        end
        def shared(depth)
          tree = Tree.new(depth)
          tree.parent = tree
          return tree if depth == 0
          below = shared(depth - 1)
          tree.left = below
          tree.right = below
          tree
        end
        def total(tree) = tree ? tree.number + total(tree.left) + total(tree.right) : 0
        tree = grow(3)
        show(total(tree))
        left = tree.left if tree
        right = tree.right if tree
        right.number = 7 if right
        beside = right.parent if right
        beside.number = 9 if beside
        above = left.parent if left
        show(total(above))
        top = shared(2)
        left = top.left
        left.number = 5 if left
        show(total(top))
        itself = top.parent
        show(itself.number) if itself
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      let(:expected_output) { <<~TEXT }
        11
        23
        12
        2
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with recursive methods that store the objects they create" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        class List
          attr_accessor :head
          def initialize = @head = nil
          def fill(count)
            return if count == 0
            @head = Node.new(count, @head)
            fill(count - 1)
          end
        end
        def remember(count)
          $latest = Node.new(count, $latest)
          count == 0 ? 0 : remember(count - 1)
        end
        def drain(list, count)
          list.head = Node.new(count, list.head)
          drain(list, count - 1) unless count == 0
          list = List.new
          list.head = nil
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        list = List.new
        list.fill(3)
        show(total(list.head))
        remember(4)
        remember(1)
        show(total($latest))
        drain(list, 2)
        show(total(list.head))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct List_1;
        struct Node_2;
        struct Object {};
        struct List_1 : ::BareRuby::moving::Movable {
          ::BareRuby::aot::Node_2* head{};
        };
        struct Node_2 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_2* following{};
        };
        ::BareRuby::aot::Node_2* latest_16{};
        void visit_references(List_1& object) {
          ::BareRuby::moving::visit(object.head);
        }
        void visit_references(Node_2& object) {
          ::BareRuby::moving::visit(object.following);
        }
        struct Storages_17 : ::BareRuby::moving::Movable {} storages_17{};
        void visit_references(Storages_17&) {
          ::BareRuby::moving::visit(latest_16);
        }
        ::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1*);
        ::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1*);
        ::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1*, ::BareRuby::aot::Node_2*);
        void head_set_10(::BareRuby::aot::List_1*);
        void initialize_11(::BareRuby::aot::List_1*);
        void fill_12(::BareRuby::aot::List_1*, int32_t);
        int32_t remember_13(::BareRuby::aot::Object*, int32_t);
        void drain_14(::BareRuby::aot::Object*, ::BareRuby::aot::List_1*, int32_t);
        int32_t total_15(::BareRuby::aot::Object*, ::BareRuby::aot::Node_2*);
        ::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1* region_18) {
          *region_18 = ::BareRuby::aot::List_1{};
          ::BareRuby::aot::initialize_11(region_18);
          return region_18;
        }
        ::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2* region_19, int32_t forwarded_20, \
        ::BareRuby::aot::Node_2* forwarded_21) {
          int32_t arg_22{};
          ::BareRuby::aot::Node_2* arg_23{};
          arg_22 = forwarded_20;
          arg_23 = forwarded_21;
          *region_19 = ::BareRuby::aot::Node_2{};
          ::BareRuby::aot::initialize_7(region_19, arg_22, arg_23);
          return region_19;
        }
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2* self_24) {
          return self_24->number;
        }
        ::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2* self_25) {
          return self_25->following;
        }
        ::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2* self_26, int32_t number_27, \
        ::BareRuby::aot::Node_2* following_28) {
          self_26->number = ::BareRuby::Nilable<int32_t>{true, number_27};
          return (self_26->following = following_28);
        }
        ::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1* self_29) {
          return self_29->head;
        }
        ::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1* self_30, ::BareRuby::aot::Node_2* forwarded_31) {
          return (self_30->head = forwarded_31);
        }
        void head_set_10(::BareRuby::aot::List_1* self_32) {
          self_32->head = nullptr;
        }
        void initialize_11(::BareRuby::aot::List_1* self_33) {
          self_33->head = nullptr;
        }
        void fill_12(::BareRuby::aot::List_1* self_34, int32_t count_35) {
          ::BareRuby::moving::Room region_37{};
          int32_t arg_38{};
          ::BareRuby::aot::Node_2* arg_39{};
          ::BareRuby::aot::Node_2 region_36{};
          if (::BareRuby::Integer::same(count_35, 0)) {
            ::BareRuby::moving::leave({&region_36, region_37}, self_34);
            return;
          }
          self_34->head = (arg_38 = count_35, arg_39 = self_34->head, ::BareRuby::aot::new_4(&region_36, arg_38, \
        arg_39));
          ::BareRuby::aot::fill_12(self_34, ::BareRuby::Integer::minus(count_35, 1));
          if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
          ::BareRuby::moving::receive(region_37);
          ::BareRuby::moving::leave({&region_36, region_37}, self_34);
          return;
        }
        int32_t remember_13(::BareRuby::aot::Object* self_40, int32_t count_41) {
          ::BareRuby::moving::Room region_47{};
          int32_t value_42{};
          int32_t arg_44{};
          ::BareRuby::aot::Node_2* arg_45{};
          int32_t received_46{};
          ::BareRuby::aot::Node_2 region_43{};
          latest_16 = (arg_44 = count_41, arg_45 = latest_16, ::BareRuby::aot::new_4(&region_43, arg_44, arg_45));
          if (::BareRuby::Integer::same(count_41, 0)) {
            value_42 = 0;
          } else {
            received_46 = ::BareRuby::aot::remember_13(self_40, ::BareRuby::Integer::minus(count_41, 1));
            if (region_47.small()) region_47.start = __builtin_alloca(region_47.grow());
            ::BareRuby::moving::receive(region_47);
            value_42 = received_46;
          }
          ::BareRuby::moving::leave({&region_43, region_47}, &::BareRuby::aot::storages_17);
          return value_42;
        }
        void drain_14(::BareRuby::aot::Object* self_48, ::BareRuby::aot::List_1* list_49, int32_t count_50) {
          ::BareRuby::aot::List_1* passed_51{list_49};
          ::BareRuby::moving::Room region_60{};
          ::BareRuby::aot::List_1* arg_54{};
          int32_t arg_55{};
          ::BareRuby::aot::Node_2* arg_56{};
          ::BareRuby::aot::Node_2* arg_57{};
          ::BareRuby::aot::List_1* arg_58{};
          int32_t arg_59{};
          ::BareRuby::aot::Node_2 region_52{};
          ::BareRuby::aot::List_1 region_53{};
          (arg_54 = list_49, arg_57 = (arg_55 = count_50, arg_56 = ::BareRuby::aot::head_8(list_49), \
        ::BareRuby::aot::new_4(&region_52, arg_55, arg_56)), ::BareRuby::aot::head_set_9(arg_54, arg_57));
          if (::BareRuby::Integer::same(count_50, 0)) {
          } else {
            (arg_58 = list_49, arg_59 = ::BareRuby::Integer::minus(count_50, 1), ::BareRuby::aot::drain_14(self_48, \
        arg_58, arg_59));
            if (region_60.small()) region_60.start = __builtin_alloca(region_60.grow());
            ::BareRuby::moving::receive(region_60);
          }
          list_49 = ::BareRuby::aot::new_3(&region_53);
          ::BareRuby::aot::head_set_10(list_49);
          ::BareRuby::moving::leave({&region_52, region_60, &region_53}, list_49, passed_51);
          return;
        }
        int32_t total_15(::BareRuby::aot::Object* self_61, ::BareRuby::aot::Node_2* node_62) {
          int32_t sum_63{};
          int32_t arg_64{};
          ::BareRuby::aot::Node_2* arg_65{};
          ::BareRuby::Nilable<int32_t> arg_66{};
          ::BareRuby::aot::Node_2* arg_67{};
          sum_63 = 0;
          while (node_62 != nullptr) {
            sum_63 = (arg_64 = sum_63, arg_66 = (arg_65 = node_62, (arg_65 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_5(arg_65)), (arg_66.present ? ::BareRuby::Integer::plus(arg_64, \
        arg_66.value) : (std::terminate(), int32_t{})));
            node_62 = (arg_67 = node_62, (arg_67 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_6(arg_67));
          }
          return sum_63;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_71{};
            ::BareRuby::moving::Room region_72{};
            ::BareRuby::moving::Room region_73{};
            ::BareRuby::moving::Room region_74{};
            ::BareRuby::aot::Object* self_68{&main_object};
            ::BareRuby::aot::List_1* list_69{};
            ::BareRuby::aot::List_1 region_70{};
            list_69 = ::BareRuby::aot::new_3(&region_70);
            ::BareRuby::aot::fill_12(list_69, 3);
            if (region_71.small()) region_71.start = __builtin_alloca(region_71.grow());
            ::BareRuby::moving::receive(region_71);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::head_8(list_69)));
            ::BareRuby::aot::remember_13(self_68, 4);
            if (region_72.small()) region_72.start = __builtin_alloca(region_72.grow());
            ::BareRuby::moving::receive(region_72);
            ::BareRuby::aot::remember_13(self_68, 1);
            if (region_73.small()) region_73.start = __builtin_alloca(region_73.grow());
            ::BareRuby::moving::receive(region_73);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::latest_16));
            ::BareRuby::aot::drain_14(self_68, list_69, 2);
            if (region_74.small()) region_74.start = __builtin_alloca(region_74.grow());
            ::BareRuby::moving::receive(region_74);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::head_8(list_69)));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n11\n9\n") }
    end

    context "with constructors that create objects of their own class for their instance variables" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Tree
          attr_reader :left, :right, :depth
          def initialize(depth)
            @depth = depth
            @left = 0 < depth ? Tree.new(depth - 1) : nil
            @right = 1 < depth ? Tree.new(depth - 2) : nil
          end
        end
        class Registry
          @trees = nil
          def self.trees = @trees
          def self.plant(depth)
            @trees = Tree.new(depth)
            plant(depth - 1) if 0 < depth
            @trees = Tree.new(depth) if 2 < depth
          end
        end
        def total(tree) = tree ? tree.depth + total(tree.left) + total(tree.right) : 0
        show(total(Tree.new(4)))
        Registry.plant(3)
        show(total(Registry.trees))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("14\n7\n") }
    end

    context "with methods that return the objects they receive from a recursive method or a super" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number
          attr_accessor :following
          def initialize(number)
            @number = number
            @following = nil
          end
        end
        class Builder
          def build(count)
            return if count == 0
            node = Node.new(count)
            node.following = build(count - 1)
            node
          end
        end
        class Doubler < Builder
          def build(count)
            first = super(count)
            second = super
            node = Node.new(100)
            node.following = first
            last = first
            while last
              following = last.following
              break unless following
              last = following
            end
            last.following = second if last
            node
          end
        end
        def wrapped(builder, count)
          list = builder&.build(count)
          list ? list : Node.new(7)
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        show(total(wrapped(Builder.new, 3)))
        doubled = wrapped(Doubler.new, 1)
        other = wrapped(Builder.new, 0)
        show(total(doubled))
        show(total(other))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n302\n7\n") }
    end

    context "with recursive methods that return arrays and ranges" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          def begin = @begin
          def end = @end
        end
        class Pair
          attr_reader :numbers, :span
          def initialize(numbers, span)
            @numbers = numbers
            @span = span
          end
        end
        def pairs(count)
          return [Pair.new([count, 5], count..9), nil] if count == 0
          below = pairs(count - 1)
          [Pair.new([count, 6], (count + 1)...20), below[0]]
        end
        def span(count) = count == 0 ? (1..3) : span(count - 1)
        all = pairs(2)
        first = all[0]
        second = all[1]
        if first
          numbers = first.numbers
          show(numbers[0] + numbers[1])
          ends = first.span
          show(ends.begin + ends.end)
        end
        if second
          others = second.numbers
          show(others[0] + others[1])
        end
        last = span(2)
        show(last.begin + last.end)
      RUBY

      let(:array_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstdint>
        #include "moving.hpp"
        namespace BareRuby {
        template <typename T>
        struct Array : moving::Movable {
          T* elements;
          int32_t length;
          template <typename Index>
          T* at(Index index) const {
            const auto position = index < 0 ? index + length : index;
            return position >= 0 && position < length ? elements + position : nullptr;
          }
        };
        template <typename T, int32_t Capacity>
        struct ArrayRegion {
          std::array<T, Capacity> elements;
          Array<T> array;
          Array<T>* assign(const std::array<T, Capacity>& values) {
            elements = values;
            array = {{}, elements.data(), Capacity};
            return &array;
          }
        };
        template <typename T>
        constexpr std::size_t elements_offset() {
          return (sizeof(Array<T>) + alignof(T) - 1) / alignof(T) * alignof(T);
        }
        template <typename T>
        std::size_t object_size(const Array<T>& array) {
          return elements_offset<T>() + array.length * sizeof(T);
        }
        template <typename T>
        void* copy_object(const Array<T>& array, void* place) {
          auto* copy = static_cast<Array<T>*>(std::memcpy(place, &array, sizeof(Array<T>)));
          void* elements = static_cast<unsigned char*>(place) + elements_offset<T>();
          copy->elements = static_cast<T*>(std::memcpy(elements, array.elements, array.length * sizeof(T)));
          return copy;
        }
        template <typename T>
        void visit_references(Array<T>& array) {
          for (int32_t index = 0; index < array.length; index++) moving::visit(array.elements[index]);
        }
        }
      CPP

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pair_1;
        struct Range_2;
        struct Object {};
        struct Pair_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Array<int32_t>* numbers{};
          ::BareRuby::aot::Range_2* span{};
        };
        struct Range_2 : ::BareRuby::moving::Movable {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        void visit_references(Pair_1& object) {
          ::BareRuby::moving::visit(object.numbers);
          ::BareRuby::moving::visit(object.span);
        }
        void visit_references(Range_2&) {
        }
        ::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>*, int32_t);
        int32_t begin_7(::BareRuby::aot::Range_2*);
        int32_t end_8(::BareRuby::aot::Range_2*);
        ::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1*);
        ::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1*);
        ::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object*, \
        ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>*, ::BareRuby::aot::Pair_1*, \
        ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*, int32_t);
        ::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object*, ::BareRuby::aot::Range_2*, int32_t);
        ::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1* region_15, ::BareRuby::Array<int32_t>* forwarded_16, \
        ::BareRuby::aot::Range_2* forwarded_17) {
          ::BareRuby::Array<int32_t>* arg_18{};
          ::BareRuby::aot::Range_2* arg_19{};
          arg_18 = forwarded_16;
          arg_19 = forwarded_17;
          *region_15 = ::BareRuby::aot::Pair_1{};
          ::BareRuby::aot::initialize_11(region_15, arg_18, arg_19);
          return region_15;
        }
        ::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1* region_20, ::BareRuby::Array<int32_t>* forwarded_21, \
        ::BareRuby::aot::Range_2* forwarded_22) {
          ::BareRuby::Array<int32_t>* arg_23{};
          ::BareRuby::aot::Range_2* arg_24{};
          arg_23 = forwarded_21;
          arg_24 = forwarded_22;
          *region_20 = ::BareRuby::aot::Pair_1{};
          ::BareRuby::aot::initialize_12(region_20, arg_23, arg_24);
          return region_20;
        }
        ::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>* self_25, int32_t index_26) {
          ::BareRuby::aot::Pair_1** element_27{};
          return (element_27 = self_25->at(index_26), element_27 != nullptr ? *element_27 : nullptr);
        }
        ::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>* self_28, int32_t index_29) {
          int32_t* element_30{};
          return (element_30 = self_28->at(index_29), element_30 != nullptr ? ::BareRuby::Nilable<int32_t>{true, \
        *element_30} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t begin_7(::BareRuby::aot::Range_2* self_31) {
          return self_31->begin;
        }
        int32_t end_8(::BareRuby::aot::Range_2* self_32) {
          return self_32->end;
        }
        ::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1* self_33) {
          return self_33->numbers;
        }
        ::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1* self_34) {
          return self_34->span;
        }
        ::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1* self_35, ::BareRuby::Array<int32_t>* \
        numbers_36, ::BareRuby::aot::Range_2* span_37) {
          self_35->numbers = numbers_36;
          return (self_35->span = span_37);
        }
        ::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1* self_38, ::BareRuby::Array<int32_t>* \
        numbers_39, ::BareRuby::aot::Range_2* span_40) {
          self_38->numbers = numbers_39;
          return (self_38->span = span_40);
        }
        ::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object* self_41, \
        ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>* region_42, ::BareRuby::aot::Pair_1* region_43, \
        ::BareRuby::ArrayRegion<int32_t, 2>* region_44, ::BareRuby::aot::Range_2* region_45, int32_t count_46) {
          ::BareRuby::moving::Room region_56{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* below_47{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_48{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_53{};
          ::BareRuby::Array<int32_t>* arg_54{};
          ::BareRuby::aot::Range_2* arg_55{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_57{};
          ::BareRuby::Array<int32_t>* arg_58{};
          ::BareRuby::aot::Range_2* arg_59{};
          ::BareRuby::aot::Pair_1* arg_60{};
          ::BareRuby::aot::Pair_1* arg_61{};
          ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_49{};
          ::BareRuby::aot::Pair_1 region_50{};
          ::BareRuby::ArrayRegion<int32_t, 2> region_51{};
          ::BareRuby::aot::Range_2 region_52{};
          if (::BareRuby::Integer::same(count_46, 0)) {
            value_53 = region_42->assign({(arg_54 = region_44->assign({count_46, 5}), arg_55 = &(*region_45 = \
        ::BareRuby::aot::Range_2{{}, count_46, 9, false}), ::BareRuby::aot::new_3(region_43, arg_54, arg_55)), \
        nullptr});
            ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_53);
            return value_53;
          }
          received_57 = ::BareRuby::aot::pairs_13(self_41, region_42, region_43, region_44, region_45, \
        ::BareRuby::Integer::minus(count_46, 1));
          if (region_56.small()) region_56.start = __builtin_alloca(region_56.grow());
          ::BareRuby::moving::receive(region_56, received_57);
          below_47 = received_57;
          value_48 = (arg_60 = (arg_58 = region_51.assign({count_46, 6}), arg_59 = &(region_52 = \
        ::BareRuby::aot::Range_2{{}, ::BareRuby::Integer::plus(count_46, 1), 20, true}), \
        ::BareRuby::aot::new_4(&region_50, arg_58, arg_59)), arg_61 = ::BareRuby::aot::aref_5(below_47, 0), \
        region_49.assign({arg_60, arg_61}));
          ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_48);
          return value_48;
        }
        ::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object* self_62, ::BareRuby::aot::Range_2* region_63, \
        int32_t count_64) {
          if (::BareRuby::Integer::same(count_64, 0)) {
            return &(*region_63 = ::BareRuby::aot::Range_2{{}, 1, 3, false});
          } else {
            return ::BareRuby::aot::span_14(self_62, region_63, ::BareRuby::Integer::minus(count_64, 1));
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_79{};
            ::BareRuby::aot::Object* self_65{&main_object};
            ::BareRuby::Array<::BareRuby::aot::Pair_1*>* all_66{};
            ::BareRuby::aot::Pair_1* first_67{};
            ::BareRuby::aot::Pair_1* second_68{};
            ::BareRuby::Array<int32_t>* numbers_69{};
            ::BareRuby::aot::Range_2* ends_70{};
            ::BareRuby::Array<int32_t>* others_71{};
            ::BareRuby::aot::Range_2* last_72{};
            ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_78{};
            ::BareRuby::aot::Pair_1* arg_80{};
            ::BareRuby::Array<int32_t>* arg_81{};
            ::BareRuby::Nilable<int32_t> arg_82{};
            ::BareRuby::Array<int32_t>* arg_83{};
            ::BareRuby::Nilable<int32_t> arg_84{};
            ::BareRuby::aot::Pair_1* arg_85{};
            ::BareRuby::aot::Range_2* arg_86{};
            int32_t arg_87{};
            ::BareRuby::aot::Range_2* arg_88{};
            int32_t arg_89{};
            ::BareRuby::aot::Pair_1* arg_90{};
            ::BareRuby::Array<int32_t>* arg_91{};
            ::BareRuby::Nilable<int32_t> arg_92{};
            ::BareRuby::Array<int32_t>* arg_93{};
            ::BareRuby::Nilable<int32_t> arg_94{};
            int32_t arg_95{};
            int32_t arg_96{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_73{};
            ::BareRuby::aot::Pair_1 region_74{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_75{};
            ::BareRuby::aot::Range_2 region_76{};
            ::BareRuby::aot::Range_2 region_77{};
            received_78 = ::BareRuby::aot::pairs_13(self_65, &region_73, &region_74, &region_75, &region_76, 2);
            if (region_79.small()) region_79.start = __builtin_alloca(region_79.grow());
            ::BareRuby::moving::receive(region_79, received_78);
            all_66 = received_78;
            first_67 = ::BareRuby::aot::aref_5(all_66, 0);
            second_68 = ::BareRuby::aot::aref_5(all_66, 1);
            if (first_67 != nullptr) {
              numbers_69 = (arg_80 = first_67, (arg_80 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::numbers_9(arg_80));
              ::BareRuby::Object::show((arg_82 = (arg_81 = numbers_69, (arg_81 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::aref_6(arg_81, 0)), arg_84 = (arg_83 = numbers_69, (arg_83 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_83, 1)), (arg_82.present ? \
        static_cast<void>(0) : std::terminate()), (arg_84.present ? ::BareRuby::Integer::plus(arg_82.value, \
        arg_84.value) : (std::terminate(), int32_t{}))));
              ends_70 = (arg_85 = first_67, (arg_85 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::span_10(arg_85));
              ::BareRuby::Object::show((arg_87 = (arg_86 = ends_70, (arg_86 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::begin_7(arg_86)), arg_89 = (arg_88 = ends_70, (arg_88 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::end_8(arg_88)), ::BareRuby::Integer::plus(arg_87, \
        arg_89)));
            }
            if (second_68 != nullptr) {
              others_71 = (arg_90 = second_68, (arg_90 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::numbers_9(arg_90));
              ::BareRuby::Object::show((arg_92 = (arg_91 = others_71, (arg_91 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::aref_6(arg_91, 0)), arg_94 = (arg_93 = others_71, (arg_93 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_93, 1)), (arg_92.present ? \
        static_cast<void>(0) : std::terminate()), (arg_94.present ? ::BareRuby::Integer::plus(arg_92.value, \
        arg_94.value) : (std::terminate(), int32_t{}))));
            }
            last_72 = ::BareRuby::aot::span_14(self_65, &region_77, 2);
            ::BareRuby::Object::show((arg_95 = ::BareRuby::aot::begin_7(last_72), arg_96 = \
        ::BareRuby::aot::end_8(last_72), ::BareRuby::Integer::plus(arg_95, arg_96)));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("array.hpp")).to eq(array_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("8\n23\n7\n4\n") }
    end

    context "with a native method that reads the objects that a recursive method returns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :total, function: :total, returns: Int, parameters: { link: Link }
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Link
          def initialize(values, following)
            @values = values
            @following = following
          end
        end
        def link(count) = count == 0 ? nil : Link.new([count, 10], link(count - 1))
        links = link(4)
        show(total(links)) if links
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"

        namespace BareRuby::aot {
        struct Link;
        struct Link : ::BareRuby::moving::Movable {
          ::BareRuby::Array<int32_t>* values{};
          ::BareRuby::aot::Link* following{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Object::total(BareRuby::aot::Link* link) {
          if (link == nullptr) return 0;
          return link->values->elements[0] * link->values->elements[1] + total(link->following);
        }
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("100\n") }
    end

    context "with a loop that links each object it creates to the ones before it" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        head = nil
        i = 0
        while i < 5
          head = Node.new(i, head)
          i += 1
        end
        sum = 0
        while head
          sum += head.number
          head = head.following
        end
        show(sum)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_6, int32_t forwarded_7, \
        ::BareRuby::aot::Node_1* forwarded_8) {
          int32_t arg_9{};
          ::BareRuby::aot::Node_1* arg_10{};
          arg_9 = forwarded_7;
          arg_10 = forwarded_8;
          *region_6 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_5(region_6, arg_9, arg_10);
          return region_6;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_11) {
          return self_11->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
          return self_12->following;
        }
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_13, int32_t number_14, \
        ::BareRuby::aot::Node_1* following_15) {
          self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14};
          return (self_13->following = following_15);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_23{};
            ::BareRuby::aot::Object* self_16{&main_object};
            ::BareRuby::aot::Node_1* head_17{};
            int32_t i_18{};
            int32_t sum_19{};
            int32_t arg_21{};
            ::BareRuby::aot::Node_1* arg_22{};
            int32_t arg_24{};
            ::BareRuby::aot::Node_1* arg_25{};
            ::BareRuby::Nilable<int32_t> arg_26{};
            ::BareRuby::aot::Node_1* arg_27{};
            head_17 = nullptr;
            i_18 = 0;
            while (::BareRuby::Integer::less(i_18, 5)) {
              ::BareRuby::aot::Node_1 region_20{};
              head_17 = (arg_21 = i_18, arg_22 = head_17, ::BareRuby::aot::new_2(&region_20, arg_21, arg_22));
              i_18 = ::BareRuby::Integer::plus(i_18, 1);
              ::BareRuby::moving::leave({region_23, &region_20}, head_17);
              if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
              ::BareRuby::moving::receive(region_23, head_17);
            }
            sum_19 = 0;
            while (head_17 != nullptr) {
              sum_19 = (arg_24 = sum_19, arg_26 = (arg_25 = head_17, (arg_25 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_3(arg_25)), (arg_26.present ? ::BareRuby::Integer::plus(arg_24, \
        arg_26.value) : (std::terminate(), int32_t{})));
              head_17 = (arg_27 = head_17, (arg_27 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_27));
            }
            ::BareRuby::Object::show(sum_19);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n") }
    end

    context "with a million runs of a loop that keeps no more than a few of the objects it creates" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :%, function: :modulo, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        head = nil
        i = 0
        while i < 1000000
          head = Node.new(i, i % 7 == 0 ? nil : head)
          i += 1
        end
        count = 0
        while head
          count += 1
          show(head.number)
          head = head.following
        end
        show(count)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::modulo(int32_t value, int32_t other) { return value % other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("999999\n1\n") }
    end

    context "with a loop that joins the string of the run before it" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        text = ""
        i = 0
        while i < 3
          text = "#{text}ab"
          i += 1
        end
        show(text)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_5{"", 0};
        const ::BareRuby::String string_7{"ab", 2};
        }

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
            ::BareRuby::String* text_2{};
            int32_t i_3{};
            ::BareRuby::String* value_6{};
            std::array<const ::BareRuby::String*, 2> parts_8{};
            void* bytes_9{};
            ::BareRuby::String region_4{};
            text_2 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_5);
            i_3 = 0;
            while (::BareRuby::Integer::less(i_3, 3)) {
              value_6 = text_2;
              parts_8 = {value_6, &::BareRuby::aot::string_7};
              bytes_9 = __builtin_alloca(::BareRuby::joined_length(parts_8));
              region_4 = ::BareRuby::join(parts_8, bytes_9);
              text_2 = &region_4;
              i_3 = ::BareRuby::Integer::plus(i_3, 1);
            }
            ::BareRuby::Object::show(text_2);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("ababab\n") }
    end

    context "with loops that a next, a break, a return or their conditions leave" do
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
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        def total(node)
          sum = 0
          while node
            sum = sum + sum + node.number
            node = node.following
          end
          sum
        end
        def skipped
          head = nil
          i = 0
          while i < 5
            head = Node.new(i, head)
            i += 1
            next if i == 2
            head = Node.new(1, head)
          end
          total(head)
        end
        def broken
          head = nil
          i = 0
          found = while i < 5
            head = Node.new(i, head)
            break Node.new(3, head) if i == 3
            i += 1
          end
          total(found) + total(head)
        end
        def returned(limit)
          head = nil
          i = 0
          while i < 5
            head = Node.new(i, head)
            return Node.new(4, head) if i == limit
            i += 1
          end
          head
        end
        def tested
          head = nil
          i = 0
          while total(head = Node.new(i, head)) < 40
            head = Node.new(1, head)
            i += 1
          end
          total(head)
        end
        def nested
          rows = nil
          i = 0
          while i < 3
            row = nil
            j = 0
            while j < 3
              row = Node.new(j, row)
              rows = Node.new(i, rows) if j == i
              j += 1
            end
            rows = Node.new(total(row), rows)
            i += 1
          end
          total(rows)
        end
        show(skipped)
        show(broken)
        show(total(returned(2)))
        show(total(returned(7)))
        show(tested)
        show(nested)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        int32_t total_6(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
        int32_t skipped_7(::BareRuby::aot::Object*);
        int32_t broken_8(::BareRuby::aot::Object*);
        ::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*, int32_t);
        int32_t tested_10(::BareRuby::aot::Object*);
        int32_t nested_11(::BareRuby::aot::Object*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_12, int32_t forwarded_13, \
        ::BareRuby::aot::Node_1* forwarded_14) {
          int32_t arg_15{};
          ::BareRuby::aot::Node_1* arg_16{};
          arg_15 = forwarded_13;
          arg_16 = forwarded_14;
          *region_12 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_5(region_12, arg_15, arg_16);
          return region_12;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_17) {
          return self_17->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_18) {
          return self_18->following;
        }
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_19, int32_t number_20, \
        ::BareRuby::aot::Node_1* following_21) {
          self_19->number = ::BareRuby::Nilable<int32_t>{true, number_20};
          return (self_19->following = following_21);
        }
        int32_t total_6(::BareRuby::aot::Object* self_22, ::BareRuby::aot::Node_1* node_23) {
          int32_t sum_24{};
          int32_t arg_25{};
          int32_t arg_26{};
          int32_t arg_27{};
          ::BareRuby::aot::Node_1* arg_28{};
          ::BareRuby::Nilable<int32_t> arg_29{};
          ::BareRuby::aot::Node_1* arg_30{};
          sum_24 = 0;
          while (node_23 != nullptr) {
            sum_24 = (arg_27 = (arg_25 = sum_24, arg_26 = sum_24, ::BareRuby::Integer::plus(arg_25, arg_26)), arg_29 = \
        (arg_28 = node_23, (arg_28 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_3(arg_28)), (arg_29.present ? ::BareRuby::Integer::plus(arg_27, arg_29.value) : \
        (std::terminate(), int32_t{})));
            node_23 = (arg_30 = node_23, (arg_30 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_30));
          }
          return sum_24;
        }
        int32_t skipped_7(::BareRuby::aot::Object* self_31) {
          ::BareRuby::moving::Room region_38{};
          ::BareRuby::aot::Node_1* head_32{};
          int32_t i_33{};
          int32_t arg_36{};
          ::BareRuby::aot::Node_1* arg_37{};
          head_32 = nullptr;
          i_33 = 0;
          while (::BareRuby::Integer::less(i_33, 5)) {
            ::BareRuby::aot::Node_1 region_34{};
            ::BareRuby::aot::Node_1 region_35{};
            head_32 = (arg_36 = i_33, arg_37 = head_32, ::BareRuby::aot::new_2(&region_34, arg_36, arg_37));
            i_33 = ::BareRuby::Integer::plus(i_33, 1);
            if (::BareRuby::Integer::same(i_33, 2)) {
              ::BareRuby::moving::leave({region_38, &region_34, &region_35}, head_32);
              if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
              ::BareRuby::moving::receive(region_38, head_32);
              continue;
            }
            head_32 = ::BareRuby::aot::new_2(&region_35, 1, head_32);
            ::BareRuby::moving::leave({region_38, &region_34, &region_35}, head_32);
            if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
            ::BareRuby::moving::receive(region_38, head_32);
          }
          return ::BareRuby::aot::total_6(self_31, head_32);
        }
        int32_t broken_8(::BareRuby::aot::Object* self_39) {
          ::BareRuby::moving::Room region_47{};
          ::BareRuby::aot::Node_1* head_40{};
          int32_t i_41{};
          ::BareRuby::aot::Node_1* found_42{};
          int32_t arg_45{};
          ::BareRuby::aot::Node_1* arg_46{};
          int32_t arg_48{};
          int32_t arg_49{};
          ::BareRuby::aot::Node_1 region_43{};
          head_40 = nullptr;
          i_41 = 0;
          while (true) {
            if (!(::BareRuby::Integer::less(i_41, 5))) {
              found_42 = nullptr;
              break;
            }
            ::BareRuby::aot::Node_1 region_44{};
            head_40 = (arg_45 = i_41, arg_46 = head_40, ::BareRuby::aot::new_2(&region_44, arg_45, arg_46));
            if (::BareRuby::Integer::same(i_41, 3)) {
              found_42 = ::BareRuby::aot::new_2(&region_43, 3, head_40);
              ::BareRuby::moving::leave({region_47, &region_44}, found_42, head_40);
              if (region_47.small()) region_47.start = __builtin_alloca(region_47.grow());
              ::BareRuby::moving::receive(region_47, found_42, head_40);
              break;
            }
            i_41 = ::BareRuby::Integer::plus(i_41, 1);
            ::BareRuby::moving::leave({region_47, &region_44}, head_40);
            if (region_47.small()) region_47.start = __builtin_alloca(region_47.grow());
            ::BareRuby::moving::receive(region_47, head_40);
          }
          return (arg_48 = ::BareRuby::aot::total_6(self_39, found_42), arg_49 = ::BareRuby::aot::total_6(self_39, \
        head_40), ::BareRuby::Integer::plus(arg_48, arg_49));
        }
        ::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object* self_50, ::BareRuby::aot::Node_1* region_51, \
        int32_t limit_52) {
          ::BareRuby::moving::Room region_62{};
          ::BareRuby::aot::Node_1* head_53{};
          int32_t i_54{};
          ::BareRuby::aot::Node_1* value_55{};
          int32_t arg_57{};
          ::BareRuby::aot::Node_1* arg_58{};
          int32_t arg_59{};
          int32_t arg_60{};
          ::BareRuby::aot::Node_1* value_61{};
          head_53 = nullptr;
          i_54 = 0;
          while (::BareRuby::Integer::less(i_54, 5)) {
            ::BareRuby::aot::Node_1 region_56{};
            head_53 = (arg_57 = i_54, arg_58 = head_53, ::BareRuby::aot::new_2(&region_56, arg_57, arg_58));
            if ((arg_59 = i_54, arg_60 = limit_52, ::BareRuby::Integer::same(arg_59, arg_60))) {
              value_61 = ::BareRuby::aot::new_2(region_51, 4, head_53);
              ::BareRuby::moving::leave({region_62, &region_56}, value_61);
              return value_61;
            }
            i_54 = ::BareRuby::Integer::plus(i_54, 1);
            ::BareRuby::moving::leave({region_62, &region_56}, head_53);
            if (region_62.small()) region_62.start = __builtin_alloca(region_62.grow());
            ::BareRuby::moving::receive(region_62, head_53);
          }
          value_55 = head_53;
          ::BareRuby::moving::leave({region_62}, value_55);
          return value_55;
        }
        int32_t tested_10(::BareRuby::aot::Object* self_63) {
          ::BareRuby::moving::Room region_70{};
          ::BareRuby::aot::Node_1* head_64{};
          int32_t i_65{};
          int32_t arg_66{};
          ::BareRuby::aot::Node_1* arg_67{};
          ::BareRuby::aot::Node_1 region_68{};
          head_64 = nullptr;
          i_65 = 0;
          while (true) {
            if (!(::BareRuby::Integer::less(::BareRuby::aot::total_6(self_63, (head_64 = (arg_66 = i_65, arg_67 = \
        head_64, ::BareRuby::aot::new_2(&region_68, arg_66, arg_67)))), 40))) {
              ::BareRuby::moving::leave({region_70, &region_68}, head_64);
              if (region_70.small()) region_70.start = __builtin_alloca(region_70.grow());
              ::BareRuby::moving::receive(region_70, head_64);
              break;
            }
            ::BareRuby::aot::Node_1 region_69{};
            head_64 = ::BareRuby::aot::new_2(&region_69, 1, head_64);
            i_65 = ::BareRuby::Integer::plus(i_65, 1);
            ::BareRuby::moving::leave({region_70, &region_68, &region_69}, head_64);
            if (region_70.small()) region_70.start = __builtin_alloca(region_70.grow());
            ::BareRuby::moving::receive(region_70, head_64);
          }
          return ::BareRuby::aot::total_6(self_63, head_64);
        }
        int32_t nested_11(::BareRuby::aot::Object* self_71) {
          ::BareRuby::moving::Room region_85{};
          ::BareRuby::moving::Room region_88{};
          ::BareRuby::aot::Node_1* rows_72{};
          int32_t i_73{};
          ::BareRuby::aot::Node_1* row_74{};
          int32_t j_75{};
          int32_t arg_79{};
          ::BareRuby::aot::Node_1* arg_80{};
          int32_t arg_81{};
          int32_t arg_82{};
          int32_t arg_83{};
          ::BareRuby::aot::Node_1* arg_84{};
          int32_t arg_86{};
          ::BareRuby::aot::Node_1* arg_87{};
          rows_72 = nullptr;
          i_73 = 0;
          while (::BareRuby::Integer::less(i_73, 3)) {
            ::BareRuby::aot::Node_1 region_76{};
            row_74 = nullptr;
            j_75 = 0;
            while (::BareRuby::Integer::less(j_75, 3)) {
              ::BareRuby::aot::Node_1 region_77{};
              ::BareRuby::aot::Node_1 region_78{};
              row_74 = (arg_79 = j_75, arg_80 = row_74, ::BareRuby::aot::new_2(&region_77, arg_79, arg_80));
              if ((arg_81 = j_75, arg_82 = i_73, ::BareRuby::Integer::same(arg_81, arg_82))) {
                rows_72 = (arg_83 = i_73, arg_84 = rows_72, ::BareRuby::aot::new_2(&region_78, arg_83, arg_84));
              }
              j_75 = ::BareRuby::Integer::plus(j_75, 1);
              ::BareRuby::moving::leave({region_85, &region_77, &region_78}, row_74, rows_72);
              if (region_85.small()) region_85.start = __builtin_alloca(region_85.grow());
              ::BareRuby::moving::receive(region_85, row_74, rows_72);
            }
            rows_72 = (arg_86 = ::BareRuby::aot::total_6(self_71, row_74), arg_87 = rows_72, \
        ::BareRuby::aot::new_2(&region_76, arg_86, arg_87));
            i_73 = ::BareRuby::Integer::plus(i_73, 1);
            ::BareRuby::moving::leave({region_88, &region_76, region_85}, rows_72);
            if (region_88.small()) region_88.start = __builtin_alloca(region_88.grow());
            ::BareRuby::moving::receive(region_88, rows_72);
          }
          return ::BareRuby::aot::total_6(self_71, rows_72);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_94{};
            ::BareRuby::moving::Room region_99{};
            ::BareRuby::aot::Object* self_89{&main_object};
            int32_t arg_90{};
            ::BareRuby::aot::Node_1* arg_91{};
            ::BareRuby::aot::Node_1 region_92{};
            ::BareRuby::aot::Node_1* received_93{};
            int32_t arg_95{};
            ::BareRuby::aot::Node_1* arg_96{};
            ::BareRuby::aot::Node_1 region_97{};
            ::BareRuby::aot::Node_1* received_98{};
            ::BareRuby::Object::show(::BareRuby::aot::skipped_7(self_89));
            ::BareRuby::Object::show(::BareRuby::aot::broken_8(self_89));
            received_93 = ::BareRuby::aot::returned_9(self_89, &region_92, 2);
            if (region_94.small()) region_94.start = __builtin_alloca(region_94.grow());
            ::BareRuby::moving::receive(region_94, received_93);
            arg_91 = received_93;
            arg_90 = ::BareRuby::aot::total_6(self_89, arg_91);
            ::BareRuby::Object::show(arg_90);
            received_98 = ::BareRuby::aot::returned_9(self_89, &region_97, 7);
            if (region_99.small()) region_99.start = __builtin_alloca(region_99.grow());
            ::BareRuby::moving::receive(region_99, received_98);
            arg_96 = received_98;
            arg_95 = ::BareRuby::aot::total_6(self_89, arg_96);
            ::BareRuby::Object::show(arg_95);
            ::BareRuby::Object::show(::BareRuby::aot::tested_10(self_89));
            ::BareRuby::Object::show(::BareRuby::aot::nested_11(self_89));
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      let(:expected_output) { <<~TEXT }
        966
        116
        42
        98
        46
        456
      TEXT

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with exceptions that a global variable keeps after the program handles them" do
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
          attr_reader :code
          def initialize
            @code = 5
            $failed = self
          end
        end
        class KeepError < StandardError
          attr_reader :code
          def initialize
            @code = 3 unless $kept
            $kept = self
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          def next = self + 1
        end
        def maybe(flag) = flag ? 3 : nil
        def handle
          Primitive.raise_exception(KeepError)
        rescue KeepError
          0
        end
        def count(flag)
          show(maybe(flag).next)
        rescue NoMethodError
          0
        end
        i = 0
        while i < 3
          handle
          kept = $kept
          show(kept ? kept.code || 0 : 1)
          i += 1
        end
        count(true)
        count(false)
        handle
        failed = $failed
        show(failed.code || 0) if failed
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct KeepError_1;
        struct NoMethodError_2;
        struct Object {};
        struct KeepError_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        struct NoMethodError_2 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        ::BareRuby::aot::NoMethodError_2* failed_12{};
        ::BareRuby::aot::KeepError_1* kept_13{};
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1*);
        ::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1*);
        int32_t next_8(int32_t);
        ::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object*, bool);
        int32_t handle_10(::BareRuby::aot::Object*, ::BareRuby::aot::KeepError_1*);
        ::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_2*, bool);
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2* region_14) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_14 = ::BareRuby::aot::NoMethodError_2{};
          ::BareRuby::aot::initialize_5(region_14);
          throw region_14;
        }
        ::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2* self_15) {
          return self_15->code;
        }
        ::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2* self_16) {
          self_16->code = ::BareRuby::Nilable<int32_t>{true, 5};
          return (failed_12 = self_16);
        }
        ::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1* self_17) {
          return self_17->code;
        }
        ::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1* self_18) {
          if (kept_13 != nullptr) {
          } else {
            self_18->code = ::BareRuby::Nilable<int32_t>{true, 3};
          }
          return (kept_13 = self_18);
        }
        int32_t next_8(int32_t self_19) {
          return ::BareRuby::Integer::plus(self_19, 1);
        }
        ::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object* self_20, bool flag_21) {
          if (flag_21) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t handle_10(::BareRuby::aot::Object* self_22, ::BareRuby::aot::KeepError_1* region_23) {
          int32_t value_26{};
          {
            const std::size_t top_27 = ::BareRuby::exception_top;
            try {
              if (::BareRuby::handled != nullptr) std::terminate();
              *region_23 = ::BareRuby::aot::KeepError_1{};
              ::BareRuby::aot::initialize_7(region_23);
              throw region_23;
            } catch (::BareRuby::aot::KeepError_1* exception_24) {
              ::BareRuby::Handling handling_25{exception_24};
              value_26 = 0;
              ::BareRuby::exception_top = top_27;
              return value_26;
            }
          }
        }
        ::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object* self_28, ::BareRuby::aot::NoMethodError_2* \
        region_29, bool flag_30) {
          ::BareRuby::Nilable<int32_t> arg_31{};
          ::BareRuby::Nilable<int32_t> value_34{};
          {
            const std::size_t top_35 = ::BareRuby::exception_top;
            try {
              return (::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_9(self_28, flag_30), (arg_31.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(region_29)), \
        ::BareRuby::aot::next_8(arg_31.value))), ::BareRuby::Nilable<int32_t>{});
            } catch (::BareRuby::aot::NoMethodError_2* exception_32) {
              ::BareRuby::Handling handling_33{exception_32};
              value_34 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::exception_top = top_35;
              return value_34;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::KeepError_1 region_36{};
          ::BareRuby::aot::KeepError_1 region_37{};
          ::BareRuby::aot::NoMethodError_2 region_38{};
          ::BareRuby::aot::NoMethodError_2 region_39{};
          ::BareRuby::aot::NoMethodError_2 region_40{};
          ::BareRuby::aot::NoMethodError_2 region_41{};
          ::BareRuby::aot::KeepError_1 region_42{};
          ::BareRuby::aot::NoMethodError_2 region_43{};
          try {
            {
              ::BareRuby::aot::Object* self_44{&main_object};
              int32_t i_45{};
              ::BareRuby::aot::KeepError_1* kept_46{};
              ::BareRuby::aot::NoMethodError_2* failed_47{};
              std::size_t choice_48{};
              ::BareRuby::aot::KeepError_1* arg_49{};
              ::BareRuby::Nilable<int32_t> left_50{};
              ::BareRuby::aot::NoMethodError_2* arg_51{};
              ::BareRuby::Nilable<int32_t> left_52{};
              i_45 = 0;
              while (::BareRuby::Integer::less(i_45, 3)) {
                choice_48 = ::BareRuby::moving::unused({{&region_36}, {&region_37}}, {::BareRuby::aot::kept_13});
                ::BareRuby::aot::handle_10(self_44, ::BareRuby::moving::chosen({&region_36, &region_37}, choice_48));
                kept_46 = ::BareRuby::aot::kept_13;
                ::BareRuby::Object::show((kept_46 != nullptr ? ((left_50 = (arg_49 = kept_46, (arg_49 != nullptr ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(::BareRuby::moving::chosen({&region_38, \
        &region_39}, ::BareRuby::moving::unused({{&region_38}, {&region_39}}, {::BareRuby::aot::failed_12})))), \
        ::BareRuby::aot::code_6(arg_49))).present ? left_50.value : 0) : 1));
                i_45 = ::BareRuby::Integer::plus(i_45, 1);
              }
              ::BareRuby::aot::count_11(self_44, &region_40, true);
              ::BareRuby::aot::count_11(self_44, &region_41, false);
              ::BareRuby::aot::handle_10(self_44, &region_42);
              failed_47 = ::BareRuby::aot::failed_12;
              if (failed_47 != nullptr) {
                ::BareRuby::Object::show(((left_52 = (arg_51 = failed_47, (arg_51 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3(&region_43)), ::BareRuby::aot::code_4(arg_51))).present ? left_52.value \
        : 0));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n0\n0\n4\n5\n") }
    end

    context "with interpolated values whose to_s stores the objects that a recursive method creates" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :print, function: :print, returns: nil, parameters: { value: Int }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Link
          attr_reader :value, :older
          def initialize(value, older)
            @value = value
            @older = older
          end
        end
        class Tag
          def initialize(count) = @count = count
          def add(count)
            return nil if count == 0
            $links = Link.new(count, $links)
            add(count - 1)
          end
          def to_s
            add(@count)
            "tag"
          end
        end
        $links = nil
        show("#{Tag.new(3)} #{Tag.new(2)}")
        link = $links
        while link
          print(link.value)
          link = link.older
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_38{"tag", 3};
        const ::BareRuby::String string_47{" ", 1};
        }

        namespace BareRuby::aot {
        struct Tag_1;
        struct Link_2;
        struct Object {};
        struct Tag_1 {
          ::BareRuby::Nilable<int32_t> count{};
        };
        struct Link_2 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Link_2* older{};
        };
        ::BareRuby::aot::Link_2* links_11{};
        void visit_references(Link_2& object) {
          ::BareRuby::moving::visit(object.older);
        }
        struct Storages_12 : ::BareRuby::moving::Movable {} storages_12{};
        void visit_references(Storages_12&) {
          ::BareRuby::moving::visit(links_11);
        }
        ::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1*, int32_t);
        ::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, \
        ::BareRuby::aot::Link_2*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2*);
        ::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2*);
        ::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, \
        ::BareRuby::aot::Link_2*);
        int32_t initialize_8(::BareRuby::aot::Tag_1*, int32_t);
        void add_9(::BareRuby::aot::Tag_1*, ::BareRuby::Nilable<int32_t>);
        ::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1*);
        ::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1* region_13, int32_t forwarded_14) {
          *region_13 = ::BareRuby::aot::Tag_1{};
          ::BareRuby::aot::initialize_8(region_13, forwarded_14);
          return region_13;
        }
        ::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2* region_15, ::BareRuby::Nilable<int32_t> forwarded_16, \
        ::BareRuby::aot::Link_2* forwarded_17) {
          ::BareRuby::Nilable<int32_t> arg_18{};
          ::BareRuby::aot::Link_2* arg_19{};
          arg_18 = forwarded_16;
          arg_19 = forwarded_17;
          *region_15 = ::BareRuby::aot::Link_2{};
          ::BareRuby::aot::initialize_7(region_15, arg_18, arg_19);
          return region_15;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2* self_20) {
          return self_20->value;
        }
        ::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2* self_21) {
          return self_21->older;
        }
        ::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2* self_22, ::BareRuby::Nilable<int32_t> value_23, \
        ::BareRuby::aot::Link_2* older_24) {
          self_22->value = value_23;
          return (self_22->older = older_24);
        }
        int32_t initialize_8(::BareRuby::aot::Tag_1* self_25, int32_t count_26) {
          return (self_25->count = ::BareRuby::Nilable<int32_t>{true, count_26}).value;
        }
        void add_9(::BareRuby::aot::Tag_1* self_27, ::BareRuby::Nilable<int32_t> count_28) {
          ::BareRuby::moving::Room region_31{};
          ::BareRuby::Nilable<int32_t> arg_30{};
          ::BareRuby::Nilable<int32_t> arg_32{};
          ::BareRuby::aot::Link_2* arg_33{};
          ::BareRuby::Nilable<int32_t> arg_34{};
          ::BareRuby::aot::Link_2 region_29{};
          if ((arg_30 = count_28, (arg_30.present ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::Integer::same(arg_30.value, 0))) {
            ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
            return;
          }
          links_11 = (arg_32 = count_28, arg_33 = links_11, ::BareRuby::aot::new_4(&region_29, arg_32, arg_33));
          ::BareRuby::aot::add_9(self_27, ::BareRuby::Nilable<int32_t>{true, (arg_34 = count_28, (arg_34.present ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::Integer::minus(arg_34.value, 1))});
          if (region_31.small()) region_31.start = __builtin_alloca(region_31.grow());
          ::BareRuby::moving::receive(region_31);
          ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
          return;
        }
        ::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1* self_35) {
          ::BareRuby::moving::Room region_37{};
          ::BareRuby::String* value_36{};
          ::BareRuby::aot::add_9(self_35, self_35->count);
          if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
          ::BareRuby::moving::receive(region_37);
          value_36 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_38);
          ::BareRuby::moving::leave({region_37}, &::BareRuby::aot::storages_12);
          return value_36;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_46{};
            ::BareRuby::moving::Room region_51{};
            ::BareRuby::aot::Object* self_39{&main_object};
            ::BareRuby::aot::Link_2* link_40{};
            ::BareRuby::String* arg_42{};
            ::BareRuby::aot::Tag_1* value_43{};
            ::BareRuby::aot::Tag_1 region_44{};
            ::BareRuby::String* text_45{};
            ::BareRuby::aot::Tag_1* value_48{};
            ::BareRuby::aot::Tag_1 region_49{};
            ::BareRuby::String* text_50{};
            std::array<const ::BareRuby::String*, 3> parts_52{};
            void* bytes_53{};
            ::BareRuby::aot::Link_2* arg_54{};
            ::BareRuby::Nilable<int32_t> arg_55{};
            ::BareRuby::aot::Link_2* arg_56{};
            ::BareRuby::String region_41{};
            ::BareRuby::aot::links_11 = nullptr;
            value_43 = ::BareRuby::aot::new_3(&region_44, 3);
            text_45 = ::BareRuby::aot::to_s_10(value_43);
            if (region_46.small()) region_46.start = __builtin_alloca(region_46.grow());
            ::BareRuby::moving::receive(region_46);
            value_48 = ::BareRuby::aot::new_3(&region_49, 2);
            text_50 = ::BareRuby::aot::to_s_10(value_48);
            if (region_51.small()) region_51.start = __builtin_alloca(region_51.grow());
            ::BareRuby::moving::receive(region_51);
            parts_52 = {text_45, &::BareRuby::aot::string_47, text_50};
            bytes_53 = __builtin_alloca(::BareRuby::joined_length(parts_52));
            region_41 = ::BareRuby::join(parts_52, bytes_53);
            arg_42 = &region_41;
            ::BareRuby::Object::show(arg_42);
            link_40 = ::BareRuby::aot::links_11;
            while (link_40 != nullptr) {
              (arg_55 = (arg_54 = link_40, (arg_54 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_5(arg_54)), (arg_55.present ? \
        static_cast<void>(::BareRuby::Object::print(arg_55.value)) : std::terminate()));
              link_40 = (arg_56 = link_40, (arg_56 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::older_6(arg_56));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        void BareRuby::Object::print(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("tag tag\n1\n2\n1\n2\n3\n") }
    end

    context "with a loop whose operations raise exceptions that a global variable keeps" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NoMethodError < StandardError
          attr_reader :code
          def initialize
            $count = $count + 1
            @code = $count
            $kept = self unless $count == 2
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        def maybe(flag) = flag ? 3 : nil
        $count = 0
        $kept = nil
        i = 0
        while i < 4
          begin
            show(maybe(i == 0) + 1)
          rescue NoMethodError
            kept = $kept
            show(kept ? kept.code || 0 : 0)
          end
          i += 1
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct Object {};
        struct NoMethodError_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        ::BareRuby::Nilable<int32_t> count_6{};
        ::BareRuby::aot::NoMethodError_1* kept_7{};
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1*, \
        ::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_8) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_8 = ::BareRuby::aot::NoMethodError_1{};
          ::BareRuby::aot::initialize_4(region_8, region_8);
          throw region_8;
        }
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_9) {
          return self_9->code;
        }
        ::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1* self_10, \
        ::BareRuby::aot::NoMethodError_1* region_11) {
          ::BareRuby::Nilable<int32_t> arg_12{};
          ::BareRuby::Nilable<int32_t> arg_13{};
          count_6 = ::BareRuby::Nilable<int32_t>{true, (arg_12 = count_6, (arg_12.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::plus(arg_12.value, 1))};
          self_10->code = count_6;
          if ((arg_13 = count_6, (arg_13.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::same(arg_13.value, 2))) {
            return nullptr;
          } else {
            return (kept_7 = self_10);
          }
        }
        ::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object* self_14, bool flag_15) {
          if (flag_15) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::NoMethodError_1 region_16{};
          ::BareRuby::aot::NoMethodError_1 region_17{};
          ::BareRuby::aot::NoMethodError_1 region_18{};
          ::BareRuby::aot::NoMethodError_1 region_19{};
          ::BareRuby::aot::NoMethodError_1 region_20{};
          try {
            {
              ::BareRuby::aot::Object* self_21{&main_object};
              int32_t i_22{};
              ::BareRuby::Nilable<int32_t> arg_23{};
              ::BareRuby::aot::NoMethodError_1* arg_27{};
              ::BareRuby::Nilable<int32_t> left_28{};
              ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::aot::kept_7 = nullptr;
              i_22 = 0;
              while (::BareRuby::Integer::less(i_22, 4)) {
                {
                  const std::size_t top_29 = ::BareRuby::exception_top;
                  try {
                    ::BareRuby::Object::show((arg_23 = ::BareRuby::aot::maybe_5(self_21, \
        ::BareRuby::Integer::same(i_22, 0)), (arg_23.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(::BareRuby::moving::chosen({&region_16, &region_17}, \
        ::BareRuby::moving::unused({{&region_16}, {&region_17}}, {::BareRuby::aot::kept_7})))), \
        ::BareRuby::Integer::plus(arg_23.value, 1)));
                  } catch (::BareRuby::aot::NoMethodError_1* exception_24) {
                    ::BareRuby::Handling handling_25{exception_24};
                    ::BareRuby::aot::NoMethodError_1* kept_26{};
                    kept_26 = ::BareRuby::aot::kept_7;
                    ::BareRuby::Object::show((kept_26 != nullptr ? ((left_28 = (arg_27 = kept_26, (arg_27 != nullptr ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(::BareRuby::moving::chosen({&region_18, \
        &region_19, &region_20}, ::BareRuby::moving::unused({{&region_18}, {&region_19}, {&region_20}}, {kept_26, \
        ::BareRuby::aot::kept_7})))), ::BareRuby::aot::code_3(arg_27))).present ? left_28.value : 0) : 0));
                    ::BareRuby::exception_top = top_29;
                  }
                }
                i_22 = ::BareRuby::Integer::plus(i_22, 1);
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n1\n3\n") }
    end

    context "with a loop that reads the exceptions that a global variable keeps and may raise another one" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NoMethodError < StandardError
          attr_reader :code, :older
          def initialize
            @code = $kept ? 5 : 3
            @older = $kept
            $kept = self
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        end
        def maybe(flag) = flag ? 3 : nil
        def try
          show(maybe(false) + 1)
        rescue NoMethodError
          0
        end
        show(maybe(true) + 1)
        $kept = nil
        try
        begin
          show(maybe(false) + 1)
        rescue NoMethodError
          show(1)
        end
        kept = $kept
        while kept
          show(kept.code || 0)
          kept = kept.older
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct Object {};
        struct NoMethodError_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> code{};
          ::BareRuby::aot::NoMethodError_1* older{};
        };
        ::BareRuby::aot::NoMethodError_1* kept_8{};
        void visit_references(NoMethodError_1& object) {
          ::BareRuby::moving::visit(object.older);
        }
        struct Storages_9 : ::BareRuby::moving::Movable {} storages_9{};
        void visit_references(Storages_9&) {
          ::BareRuby::moving::visit(kept_8);
        }
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_1*);
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_10) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_10 = ::BareRuby::aot::NoMethodError_1{};
          ::BareRuby::aot::initialize_5(region_10);
          throw region_10;
        }
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_11) {
          return self_11->code;
        }
        ::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1* self_12) {
          return self_12->older;
        }
        ::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1* self_13) {
          if (kept_8 != nullptr) {
            self_13->code = ::BareRuby::Nilable<int32_t>{true, 5};
          } else {
            self_13->code = ::BareRuby::Nilable<int32_t>{true, 3};
          }
          self_13->older = kept_8;
          return (kept_8 = self_13);
        }
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_14, bool flag_15) {
          if (flag_15) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object* self_16, ::BareRuby::aot::NoMethodError_1* \
        region_17) {
          ::BareRuby::Nilable<int32_t> arg_18{};
          ::BareRuby::Nilable<int32_t> value_21{};
          {
            const std::size_t top_22 = ::BareRuby::exception_top;
            try {
              return (::BareRuby::Object::show((arg_18 = ::BareRuby::aot::maybe_6(self_16, false), (arg_18.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_17)), \
        ::BareRuby::Integer::plus(arg_18.value, 1))), ::BareRuby::Nilable<int32_t>{});
            } catch (::BareRuby::aot::NoMethodError_1* exception_19) {
              ::BareRuby::Handling handling_20{exception_19};
              value_21 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::exception_top = top_22;
              return value_21;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::NoMethodError_1 region_23{};
          ::BareRuby::aot::NoMethodError_1 region_24{};
          ::BareRuby::aot::NoMethodError_1 region_25{};
          try {
            {
              ::BareRuby::moving::Room region_39{};
              ::BareRuby::aot::Object* self_26{&main_object};
              ::BareRuby::aot::NoMethodError_1* kept_27{};
              ::BareRuby::Nilable<int32_t> arg_28{};
              ::BareRuby::Nilable<int32_t> arg_29{};
              ::BareRuby::aot::NoMethodError_1* arg_35{};
              ::BareRuby::Nilable<int32_t> left_36{};
              ::BareRuby::aot::NoMethodError_1* arg_37{};
              ::BareRuby::Object::show((arg_28 = ::BareRuby::aot::maybe_6(self_26, true), (arg_28.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_23)), \
        ::BareRuby::Integer::plus(arg_28.value, 1)));
              ::BareRuby::aot::kept_8 = nullptr;
              ::BareRuby::aot::try_7(self_26, &region_24);
              {
                const std::size_t top_32 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::Object::show((arg_29 = ::BareRuby::aot::maybe_6(self_26, false), (arg_29.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_25)), \
        ::BareRuby::Integer::plus(arg_29.value, 1)));
                } catch (::BareRuby::aot::NoMethodError_1* exception_30) {
                  ::BareRuby::Handling handling_31{exception_30};
                  ::BareRuby::Object::show(1);
                  ::BareRuby::exception_top = top_32;
                }
              }
              kept_27 = ::BareRuby::aot::kept_8;
              while (kept_27 != nullptr) {
                const std::size_t top_38 = ::BareRuby::exception_top;
                ::BareRuby::aot::NoMethodError_1* region_33 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
                ::BareRuby::aot::NoMethodError_1* region_34 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
                ::BareRuby::Object::show(((left_36 = (arg_35 = kept_27, (arg_35 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_33)), ::BareRuby::aot::code_3(arg_35))).present ? left_36.value : \
        0));
                kept_27 = (arg_37 = kept_27, (arg_37 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_34)), ::BareRuby::aot::older_4(arg_37));
                ::BareRuby::exception_top = top_38;
                ::BareRuby::moving::leave({region_39, region_33, region_34}, &::BareRuby::aot::storages_9, kept_27);
                if (region_39.small()) region_39.start = __builtin_alloca(region_39.grow());
                ::BareRuby::moving::receive(region_39, &::BareRuby::aot::storages_9, kept_27);
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n5\n3\n") }
    end

    context "with jumps that go through ensure clauses in a loop that keeps the objects it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NoMethodError
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :value
          attr_reader :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        list = nil
        index = 0
        while true
          index = index + 1
          begin
            list = Node.new(index, list)
            next if index < 2
            break if index == 4
          ensure
            show(index == 2 || index == 3 ? index + 10 : list.value)
          end
        end
        while list
          show(list.value)
          list = list.rest
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct NoMethodError_2;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Node_1* rest{};
        };
        struct NoMethodError_2 {};
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.rest);
        }
        [[noreturn]] void fail_NoMethodError_3();
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        [[noreturn]] void fail_NoMethodError_3() {
          ::BareRuby::aot::NoMethodError_2* region_8 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          throw region_8;
        }
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1* region_9, int32_t forwarded_10, \
        ::BareRuby::aot::Node_1* forwarded_11) {
          int32_t arg_12{};
          ::BareRuby::aot::Node_1* arg_13{};
          arg_12 = forwarded_10;
          arg_13 = forwarded_11;
          *region_9 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_7(region_9, arg_12, arg_13);
          return region_9;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1* self_14) {
          return self_14->value;
        }
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1* self_15) {
          return self_15->rest;
        }
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1* self_16, int32_t value_17, \
        ::BareRuby::aot::Node_1* rest_18) {
          self_16->value = ::BareRuby::Nilable<int32_t>{true, value_17};
          return (self_16->rest = rest_18);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::moving::Room region_29{};
              ::BareRuby::aot::Object* self_19{&main_object};
              ::BareRuby::aot::Node_1* list_20{};
              int32_t index_21{};
              int32_t arg_23{};
              ::BareRuby::aot::Node_1* arg_24{};
              ::BareRuby::Nilable<int32_t> arg_27{};
              ::BareRuby::Nilable<int32_t> arg_28{};
              ::BareRuby::Nilable<int32_t> arg_30{};
              ::BareRuby::aot::Node_1* arg_31{};
              ::BareRuby::Nilable<int32_t> arg_32{};
              ::BareRuby::aot::Node_1* arg_33{};
              list_20 = nullptr;
              index_21 = 0;
              while (true) {
                ::BareRuby::aot::Node_1 region_22{};
                index_21 = ::BareRuby::Integer::plus(index_21, 1);
                {
                  {
                    list_20 = (arg_23 = index_21, arg_24 = list_20, ::BareRuby::aot::new_4(&region_22, arg_23, arg_24));
                    if (::BareRuby::Integer::less(index_21, 2)) {
                      goto leave_25;
                    }
                    if (::BareRuby::Integer::same(index_21, 4)) {
                      goto leave_26;
                    }
                  }
                  {
                    (arg_27 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_27.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_27.value)) : std::terminate()));
                  }
                  goto end_1;
                  leave_25: {
                    (arg_28 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_28.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_28.value)) : std::terminate()));
                    ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                    if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                    ::BareRuby::moving::receive(region_29, list_20);
                    continue;
                  }
                  leave_26: {
                    (arg_30 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_30.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_30.value)) : std::terminate()));
                    ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                    if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                    ::BareRuby::moving::receive(region_29, list_20);
                    break;
                  }
                  end_1:;
                }
                ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                ::BareRuby::moving::receive(region_29, list_20);
              }
              while (list_20 != nullptr) {
                (arg_32 = (arg_31 = list_20, (arg_31 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::value_5(arg_31)), (arg_32.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_32.value)) : std::terminate()));
                list_20 = (arg_33 = list_20, (arg_33 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::rest_6(arg_33));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n12\n13\n4\n4\n3\n2\n1\n") }
    end

    context "with a recursive method that returns the objects it creates through an ensure clause" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NoMethodError
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :value
          attr_reader :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        def build(count)
          begin
            return nil if count < 1
            return Node.new(count, build(count + -1))
          ensure
            show(count + 10)
          end
        end
        list = build(3)
        while list
          show(list.value)
          list = list.rest
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct NoMethodError_2;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Node_1* rest{};
        };
        struct NoMethodError_2 {};
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.rest);
        }
        [[noreturn]] void fail_NoMethodError_3();
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* build_8(::BareRuby::aot::Object*, int32_t);
        [[noreturn]] void fail_NoMethodError_3() {
          ::BareRuby::aot::NoMethodError_2* region_9 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          throw region_9;
        }
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1* region_10, int32_t forwarded_11, \
        ::BareRuby::aot::Node_1* forwarded_12) {
          int32_t arg_13{};
          ::BareRuby::aot::Node_1* arg_14{};
          arg_13 = forwarded_11;
          arg_14 = forwarded_12;
          *region_10 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_7(region_10, arg_13, arg_14);
          return region_10;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1* self_15) {
          return self_15->value;
        }
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1* self_16) {
          return self_16->rest;
        }
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1* self_17, int32_t value_18, \
        ::BareRuby::aot::Node_1* rest_19) {
          self_17->value = ::BareRuby::Nilable<int32_t>{true, value_18};
          return (self_17->rest = rest_19);
        }
        ::BareRuby::aot::Node_1* build_8(::BareRuby::aot::Object* self_20, int32_t count_21) {
          ::BareRuby::moving::Room region_29{};
          ::BareRuby::aot::Node_1* value_23{};
          ::BareRuby::aot::Node_1* value_25{};
          int32_t arg_26{};
          ::BareRuby::aot::Node_1* arg_27{};
          ::BareRuby::aot::Node_1* received_28{};
          ::BareRuby::aot::Node_1 region_22{};
          {
            {
              if (::BareRuby::Integer::less(count_21, 1)) {
                value_23 = nullptr;
                goto leave_24;
              }
              arg_26 = count_21;
              received_28 = ::BareRuby::aot::build_8(self_20, ::BareRuby::Integer::plus(count_21, -1));
              if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
              ::BareRuby::moving::receive(region_29, received_28);
              arg_27 = received_28;
              value_25 = ::BareRuby::aot::new_4(&region_22, arg_26, arg_27);
              goto leave_30;
            }
            leave_24: {
              ::BareRuby::Object::show(::BareRuby::Integer::plus(count_21, 10));
              ::BareRuby::moving::leave({&region_22, region_29}, value_23);
              return value_23;
            }
            leave_30: {
              ::BareRuby::Object::show(::BareRuby::Integer::plus(count_21, 10));
              ::BareRuby::moving::leave({&region_22, region_29}, value_25);
              return value_25;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::moving::Room region_34{};
              ::BareRuby::aot::Object* self_31{&main_object};
              ::BareRuby::aot::Node_1* list_32{};
              ::BareRuby::aot::Node_1* received_33{};
              ::BareRuby::aot::Node_1* arg_35{};
              ::BareRuby::Nilable<int32_t> arg_36{};
              ::BareRuby::aot::Node_1* arg_37{};
              received_33 = ::BareRuby::aot::build_8(self_31, 3);
              if (region_34.small()) region_34.start = __builtin_alloca(region_34.grow());
              ::BareRuby::moving::receive(region_34, received_33);
              list_32 = received_33;
              while (list_32 != nullptr) {
                (arg_36 = (arg_35 = list_32, (arg_35 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::value_5(arg_35)), (arg_36.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_36.value)) : std::terminate()));
                list_32 = (arg_37 = list_32, (arg_37 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::rest_6(arg_37));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n11\n12\n13\n3\n2\n1\n") }
    end
  end
end

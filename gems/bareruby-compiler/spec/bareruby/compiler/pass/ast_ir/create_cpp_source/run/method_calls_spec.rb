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
  end
end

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
  end
end

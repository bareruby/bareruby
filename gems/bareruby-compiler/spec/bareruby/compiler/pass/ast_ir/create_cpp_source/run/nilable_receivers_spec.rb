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
          maybe(c)&.add((nil || (return 2); 0))
          3
        end
        def both(c)
          maybe(c).add((nil || (return 4); 0))
          missing
        end
        def picked(c) = log.add(maybe(c)&.add((nil || (return 5); 0)) ? 1 : 2)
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
  end
end

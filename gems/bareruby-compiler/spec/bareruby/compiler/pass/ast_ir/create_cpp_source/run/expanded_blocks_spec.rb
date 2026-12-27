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
  end
end

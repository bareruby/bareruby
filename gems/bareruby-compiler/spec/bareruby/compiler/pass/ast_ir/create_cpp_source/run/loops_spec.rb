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
  end
end

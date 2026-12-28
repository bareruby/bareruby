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

    context "with values that return or break before the expressions around them use them" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def log = 1
        def each_one = yield
        def argument(n) = missing(log, n, (nil || (return 2); 0), missing)
        def receiver = (nil || (return 3); 0).missing
        def assigned
          x = (nil || (return 4); 0)
          missing
        end
        def expanded(n) = missing(each_one { return n })
        def left = (nil || (return 5); 0) && missing
        def predicate
          if (nil || (return 6); 0) then missing else missing end
        end
        def chosen(c)
          x = 0
          if c
            x = 1
          elsif (nil || (return 7); 0)
            missing
          else
            missing
          end
          x
        end
        def picked(c)
          case
          when c then 1
          when (nil || (return 8); 0), missing then missing
          else missing
          end
        end
        def second(c)
          case
          when c, (nil || (return 9); 0) then 1
          when missing then missing
          else missing
          end
        end
        def looped
          while (nil || (return 10); 0)
            missing
          end
          missing
        end
        def stopped
          while (nil || (break); 0)
            missing
          end
          11
        end
        def omitted(n = (nil || (return 12); 0)) = missing
        def returned
          return (nil || (return 13); 0)
        end
        class Memo
          def self.get = (@@value ||= (nil || (return 14); 0))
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
          {
            return 3;
          }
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
  end
end

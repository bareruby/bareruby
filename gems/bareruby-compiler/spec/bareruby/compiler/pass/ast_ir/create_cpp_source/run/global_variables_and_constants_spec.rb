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
  end
end

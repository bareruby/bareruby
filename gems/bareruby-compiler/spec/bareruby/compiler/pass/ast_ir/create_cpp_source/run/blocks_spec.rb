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

      context "with methods that forward their block to a call with ..." do
        let(:source) { <<~RUBY }
          #{block_prelude}def go(n) = yield(n)
          def maybe(n, by: 1) = block_given? ? yield(n + by) : -1
          def forward(...) = go(...)
          def again(...) = forward(...)
          def after(n, ...) = maybe(n, ...)
          def nested(...) = go(5) { |x| x + maybe(...) }
          def keep(&b) = b
          v = 10
          show(forward(1) { |x| x + 1 })
          show(again(2) { |x| x + v })
          show(after(3, by: 4) { |x| x + 20 })
          show(after(3) { |x| x + 30 })
          show(after(3))
          show(after(3, &nil))
          show(after(3, &keep { |x| x + 40 }))
          show(nested(6) { |x| x + 50 })
          forward(7) { |x| v = x }
          show(v)
        RUBY

        let(:expected_text) { "2\n12\n27\n34\n-1\n-1\n44\n62\n7\n" }

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
      end

      context "with block_given? in methods that never run their block" do
        let(:source) { <<~RUBY }
          #{block_prelude}def given(&b) = block_given? ? 1 : 2
          def skip
            return 3 unless block_given?
            yield 1 if false
            4
          end
          show(given { |x| x })
          show(given)
          show(skip { |x| x })
          show(skip)
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n4\n3\n") }
      end

      context "with blocks given to new" do
        let(:source) { <<~RUBY }
          #{block_prelude}class Count
            def initialize(n, by: 1)
              @value = block_given? ? yield(n + by) : -1
            end
            def value = @value || 0
          end
          class Twice < Count
            def initialize(...)
              super(...)
              @twice = value + value
            end
            def twice = @twice || 0
          end
          class Handler
            def initialize(&block) = @block = block
            def call(n) = go(n, &@block)
            def go(n) = block_given? ? yield(n) : -1
          end
          def make(n) = Handler.new { |x| x + n }
          v = 10
          show(Count.new(1) { |x| x + 5 }.value)
          show(Count.new(2, by: 3) { |x| x + v }.value)
          show(Count.new(3).value)
          show(Count.new(3, &nil).value)
          show(Twice.new(4) { |x| x + v }.twice)
          Count.new(6) { |x| v = x }
          show(v)
          first = make(100)
          second = make(200)
          show(first.call(1))
          show(second.call(2))
          show(Handler.new.call(3))
        RUBY

        let(:expected_text) { "7\n15\n-1\n-1\n30\n7\n101\n202\n-1\n" }

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_text) }
      end

      context "with yields to blocks that take a block parameter" do
        let(:source) { <<~RUBY }
          #{block_prelude}def inlined = yield(1)
          def kept(&b) = yield(2)
          def array = yield([3, 4])
          show(inlined { |x, &b| b ? 100 : x })
          show(kept { |x, &b| b ? 100 : x })
          show(kept(&->(x, &b) { b ? 100 : x + 10 }))
          show(array { |x, y, &b| b ? 100 : x + y })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n2\n12\n7\n") }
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

      context "with supers that forward the block of the method with ..." do
        let(:source) { <<~RUBY }
          #{block_prelude}class A
            def m(n, by: 1) = block_given? ? yield(n + by) : -1
          end
          class B < A
            def m(...) = super(...)
          end
          class C < B
            def m(n, ...) = super(n + 10, ...)
          end
          v = 100
          show(B.new.m(1) { |x| x + 5 })
          show(B.new.m(2, by: 3) { |x| x + v })
          show(B.new.m(4))
          show(B.new.m(4, &nil))
          show(C.new.m(5, by: 2) { |x| x + 20 })
        RUBY

        it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n105\n-1\n-1\n37\n") }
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
            return ((::BareRuby::moving::hold(self_18), self_18->rest = rest_20));
          }
          ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_21, int32_t count_22) {
            ::BareRuby::moving::Room region_26{};
            ::BareRuby::aot::Node_1* value_23{};
            ::BareRuby::aot::Node_1 region_24{};
            ::BareRuby::aot::Node_1* value_25{};
            int32_t arg_27{};
            ::BareRuby::aot::Node_1* arg_28{};
            ::BareRuby::aot::Node_1* received_29{};
            ::BareRuby::moving::Frame frame_30{{&region_24}, {&region_26}};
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
          void again_8(::BareRuby::aot::Object* self_31, int32_t count_32, ::BareRuby::Proc block_33) {
            ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_33.environment), count_32);
            if (::BareRuby::Integer::less(1, count_32)) {
              ::BareRuby::aot::again_8(self_31, ::BareRuby::Integer::plus(count_32, -1), block_33);
            }
          }
          void block_9(::BareRuby::aot::Environment_2* environment_34, int32_t count_35) {
            ::BareRuby::moving::Room region_38{};
            ::BareRuby::aot::Node_1* list_36{};
            ::BareRuby::aot::Node_1* received_37{};
            ::BareRuby::aot::Node_1* arg_39{};
            ::BareRuby::Nilable<int32_t> arg_40{};
            ::BareRuby::aot::Node_1* arg_41{};
            ::BareRuby::moving::Frame frame_42{{}, {&region_38}};
            received_37 = ::BareRuby::aot::build_7(environment_34->self_10, count_35);
            if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
            ::BareRuby::moving::receive(region_38, received_37);
            list_36 = received_37;
            while (list_36 != nullptr) {
              (arg_40 = (arg_39 = list_36, (arg_39 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::value_4(arg_39)), (arg_40.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_40.value)) : std::terminate()));
              list_36 = (arg_41 = list_36, (arg_41 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::rest_5(arg_41));
            }
          }
          }
          namespace BareRuby::moving {
          void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
          void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::aot::Object* self_43{&main_object};
              ::BareRuby::aot::Environment_2 region_44{};
              region_44 = ::BareRuby::aot::Environment_2{};
              region_44.self_10 = self_43;
              ::BareRuby::aot::again_8(self_43, 3, ::BareRuby::Proc{1, &region_44});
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
            return ((::BareRuby::moving::hold(self_27), self_27->rest = rest_29));
          }
          ::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2* self_30, ::BareRuby::aot::Node_3* node_31) {
            return ((::BareRuby::moving::hold(self_30), self_30->node = node_31));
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
            ::BareRuby::aot::Node_3 region_41{};
            ::BareRuby::aot::Node_3* value_42{};
            int32_t arg_44{};
            ::BareRuby::aot::Node_3* arg_45{};
            ::BareRuby::aot::Node_3* received_46{};
            ::BareRuby::moving::Frame frame_47{{&region_41}, {&region_43}};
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
          void block_15(::BareRuby::aot::Environment_4* environment_48, int32_t v_49) {
            ::BareRuby::aot::Node_3* node_50{};
            ::BareRuby::aot::Flag_1* self_51{};
            int32_t w_52{};
            int32_t arg_54{};
            int32_t arg_55{};
            ::BareRuby::aot::Node_3* arg_56{};
            ::BareRuby::Nilable<int32_t> arg_57{};
            {
              ::BareRuby::aot::Flag_1 region_53{};
              self_51 = ::BareRuby::aot::new_6(&region_53);
              {
                w_52 = 5;
                ::BareRuby::Kernel::show((arg_54 = w_52, arg_55 = v_49, ::BareRuby::Integer::plus(arg_54, arg_55)));
              }
            }
            node_50 = environment_48->self_16->node;
            if (node_50 != nullptr) {
              (arg_57 = (arg_56 = node_50, (arg_56 != nullptr ? static_cast<void>(0) : std::terminate()), \
          ::BareRuby::aot::value_9(arg_56)), (arg_57.present ? \
          static_cast<void>(::BareRuby::Kernel::show(arg_57.value)) : std::terminate()));
            }
          }
          }
          namespace BareRuby::moving {
          void drop_holders() { drop<::BareRuby::aot::Node_3>(); drop<::BareRuby::aot::Holder_2>(); }
          void detach_holders() { detach<::BareRuby::aot::Node_3>(); detach<::BareRuby::aot::Holder_2>(); }
          }

          int main() {
            ::BareRuby::aot::Object main_object{};
            {
              ::BareRuby::moving::Room region_63{};
              ::BareRuby::aot::Object* self_58{&main_object};
              ::BareRuby::aot::Holder_2* arg_60{};
              ::BareRuby::aot::Node_3* arg_61{};
              ::BareRuby::aot::Node_3* received_62{};
              ::BareRuby::aot::Holder_2 region_59{};
              received_62 = ::BareRuby::aot::build_14(self_58, 2);
              if (region_63.small()) region_63.start = __builtin_alloca(region_63.grow());
              ::BareRuby::moving::receive(region_63, received_62);
              arg_61 = received_62;
              arg_60 = ::BareRuby::aot::new_7(&region_59, arg_61);
              ::BareRuby::aot::print_13(arg_60, 2);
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
  end
end

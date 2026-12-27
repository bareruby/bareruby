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
        // C++ hands the place of the throw to a catch clause, also after a move took the exception elsewhere.
        struct Moved {
          const void* from;
          void* to;
        };
        inline Moved moved{};
        template <typename T>
        T* allocate_exception() {
          std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
          if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
          exception_top = start + sizeof(T);
          if (moved.from == &exception_area[start]) moved = {};
          return new (&exception_area[start]) T{};
        }
        template <typename T>
        T* moved_exception(T* exception) {
          return moved.from == exception ? static_cast<T*>(moved.to) : exception;
        }
        inline void* allocate_exception_bytes(std::size_t size, std::size_t alignment = 1) {
          std::size_t start = (exception_top + alignment - 1) / alignment * alignment;
          if (start > sizeof(exception_area) || size > sizeof(exception_area) - start) std::terminate();
          exception_top = start + size;
          return &exception_area[start];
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
  end
end

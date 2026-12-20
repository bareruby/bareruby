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
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }

    context "with an empty program" do
      let(:source) { "" }

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          BareRuby::aot::Object main_object{};
          {
            BareRuby::aot::Object* self_1{&main_object};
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
        };
        }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp") }
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("nilable.hpp")).to eq(nilable_text) }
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
          BareRuby::aot::Object main_object{};
          {
            BareRuby::aot::Object* self_1{&main_object};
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
          BareRuby::aot::Object main_object{};
          {
            BareRuby::aot::Object* self_1{&main_object};
            BareRuby::Nilable<int32_t> f_2{};
            int32_t g_3{};
            BareRuby::Nilable<float> h_4{};
            float i_5{};
            uint8_t m_6{2};
            bool n_7{};
            f_2 = BareRuby::Nilable<int32_t>{};
            f_2 = BareRuby::Nilable<int32_t>{true, 3};
            g_3 = f_2.value;
            f_2 = BareRuby::Nilable<int32_t>{};
            h_4 = BareRuby::Nilable<float>{};
            h_4 = BareRuby::Nilable<float>{true, 1.5f};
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
          BareRuby::aot::Object main_object{};
          {
            BareRuby::aot::Object* self_1{&main_object};
            int32_t a_2{};
            int32_t h_3{};
            BareRuby::Nilable<int32_t> f_4{};
            int32_t g_5{};
            BareRuby::Nilable<int32_t> m_6{};
            uint8_t b_7{2};
            bool c_8{};
            a_2 = 1;
            h_3 = (a_2 = 4);
            f_4 = BareRuby::Nilable<int32_t>{};
            g_5 = (f_4 = BareRuby::Nilable<int32_t>{true, 5}).value;
            f_4 = BareRuby::Nilable<int32_t>{};
            f_4 = BareRuby::Nilable<int32_t>{true, (a_2 = 6)};
            m_6 = BareRuby::Nilable<int32_t>{true, 1};
            m_6 = ((f_4 = BareRuby::Nilable<int32_t>{}), BareRuby::Nilable<int32_t>{});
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
          BareRuby::aot::Object main_object{};
          {
            BareRuby::aot::Object* self_1{&main_object};
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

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

        int main() {
          {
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

        int main() {
          {
            int32_t a_1{};
            float b_2{};
            bool c_3{};
            bool d_4{};
            int32_t e_5{};
            int64_t f_6{};
            a_1 = 1;
            b_2 = 2.5f;
            c_3 = true;
            d_4 = false;
            e_5 = a_1;
            f_6 = 3000000000;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

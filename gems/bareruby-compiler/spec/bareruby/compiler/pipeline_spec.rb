# frozen_string_literal: true

require "tmpdir"
require_relative "../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "#run" do
    subject(:files) { described_class.new("main.rb").run.result }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    context "with a program that assigns a local and reads it" do
      let(:source) { <<~RUBY }
        x = nil
        x = 1
        y = x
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
            ::BareRuby::Nilable<int32_t> x_2{};
            int32_t y_3{};
            x_2 = ::BareRuby::Nilable<int32_t>{};
            x_2 = ::BareRuby::Nilable<int32_t>{true, 1};
            y_3 = x_2.value;
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

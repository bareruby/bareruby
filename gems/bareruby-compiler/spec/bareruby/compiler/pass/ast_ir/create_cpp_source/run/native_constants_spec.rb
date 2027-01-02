# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:passes) { BareRuby::Compiler::Pipeline::PASSES }
    let(:files) { passes.reduce(compile_context("main.rb")) { |input, pass| pass.new(input).run.result } }

    let(:core_text) { <<~RUBY }
      class BasicObject
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
      end
      class Integer
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
      end
    RUBY

    let(:native_text) { <<~CPP }
      #include <cstdio>
      #include "main.native.hpp"
      namespace BareRuby {
      void Object::show(int32_t value) { std::printf("%d\\n", value); }
      int32_t Integer::plus(int32_t self, int32_t other) { return self + other; }
      #{constant_text}
      }
    CPP

    context "with a constant whose value a C++ function gives" do
      let(:constant_text) { "int32_t Board::pin() { return 25; }" }
      let(:program_text) { <<~RUBY }
        class Board
          Primitive.native_const :PIN, function: :pin, returns: Int
          def self.next_pin = PIN + 1
        end
        show(Board::PIN)
        show(Board.next_pin)
      RUBY

      it { is_expected.to eq("25\n26\n") }
    end

    context "with a constant after Primitive.namespace =" do
      let(:constant_text) { "int32_t Pico::Pins::led() { return 7; }" }
      let(:program_text) { <<~RUBY }
        class Board
          Primitive.namespace = "BareRuby::Pico::Pins"
          Primitive.native_const :LED, function: :led, returns: Int
        end
        show(Board::LED)
      RUBY

      it { is_expected.to eq("7\n") }
    end
  end
end

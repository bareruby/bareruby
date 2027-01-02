# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, **core_functions, "sleep.cpp" => functions }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before do
      File.write("kernel.rb", implementation)
      File.write("main.rb", source)
    end

    let(:core_sources) { Dir.glob(File.expand_path("../../../../../core/**/*.cpp", __dir__)) }
    let(:core_functions) { core_sources.to_h { ["core_#{File.basename(it)}", File.read(it)] } }
    let(:inputs) { { entry_point: "main.rb", core_implementations:, libraries: {}, int_width: 32 } }
    let(:files) { described_class.new(**inputs).run.result }

    context "with a program that calls only the methods of core" do
      let(:core_implementations) { [] }
      let(:implementation) { "" }
      let(:functions) { "" }
      let(:source) { <<~RUBY }
        x = 3
        puts x + 4
        puts 1.5 < Float::INFINITY
      RUBY

      it { is_expected.to eq("7\ntrue\n") }
    end

    context "with a file that adds a method of a C++ function to Kernel" do
      let(:core_implementations) { %w[kernel.rb] }
      let(:implementation) { <<~RUBY }
        module Kernel
          Primitive.native_def :sleep_ms, function: :sleep_ms, returns: Int, parameters: { ms: Int }
        end
      RUBY
      let(:functions) { <<~CPP }
        #include "kernel.native.hpp"
        int32_t BareRuby::Kernel::sleep_ms(int32_t ms) { return ms; }
      CPP
      let(:source) { "puts sleep_ms(20) + 1\n" }

      it { is_expected.to eq("21\n") }
    end

    context "with a file that defines a method of core again" do
      let(:core_implementations) { %w[kernel.rb] }
      let(:implementation) { <<~RUBY }
        class Numeric
          def integer? = 1 > 0
        end
      RUBY
      let(:functions) { "" }
      let(:source) { "puts 1.5.integer?\n" }

      it { is_expected.to eq("true\n") }
    end

    context "with a program that defines a method of a core implementation again" do
      let(:core_implementations) { %w[kernel.rb] }
      let(:implementation) { <<~RUBY }
        module Kernel
          def level = 1
        end
      RUBY
      let(:functions) { "" }
      let(:source) { <<~RUBY }
        module Kernel
          def level = 2
        end
        puts level
      RUBY

      it { is_expected.to eq("2\n") }
    end
  end
end

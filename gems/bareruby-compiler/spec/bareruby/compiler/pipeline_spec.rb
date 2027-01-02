# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"
require_relative "../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "#run" do
    subject(:files) { described_class.new(**inputs).run.result }

    let(:inputs) { { entry_point: "main.rb", core_implementations: [], libraries: {}, int_width: 32 } }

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

  describe "the process that requires the pipeline in a bundle" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, chdir: directory) } }

    let(:gem_directory) { File.expand_path("../../..", __dir__) }
    let(:script) { "require 'bareruby/compiler/pipeline'; puts BareRuby::Compiler::Pipeline" }
    let(:command) { [RbConfig.ruby, "-r", "bundler/setup", "-e", script] }
    let(:directory) { Dir.mktmpdir }

    after { FileUtils.remove_entry(directory) }

    context "with only bareruby-compiler in the Gemfile" do
      let(:gemfile) { <<~RUBY }
        source "https://rubygems.org"

        gem "bareruby-compiler", path: "#{gem_directory}"
      RUBY

      before { File.write(File.join(directory, "Gemfile"), gemfile) }

      it { expect(result.first).to eq("BareRuby::Compiler::Pipeline\n") }
    end
  end
end

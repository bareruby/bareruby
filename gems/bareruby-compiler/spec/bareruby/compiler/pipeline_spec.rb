# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"
require_relative "../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "::CORE_FILES" do
    subject { described_class::CORE_FILES }

    let(:core_directory) { File.expand_path("../../../core", __dir__) }

    context "with the files under core" do
      let(:names) { Dir.glob("**/*.rb", base: core_directory) }

      it { is_expected.to match_array(names) }
    end
  end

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

      let(:main_source) { files.fetch("main.cpp") }

      let(:expected_text) { <<~CPP }
          {
            ::BareRuby::aot::Object* self{&main_object};
            ::BareRuby::Nilable<int32_t> x{};
            int32_t y{};
            x = ::BareRuby::Nilable<int32_t>{};
            x = ::BareRuby::Nilable<int32_t>{true, 1};
            y = x.value;
          }
        }
      CPP

      # The numbers after the names count the variables of core too.
      it { expect(main_source.gsub(/_\d+/, "")).to end_with(expected_text) }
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

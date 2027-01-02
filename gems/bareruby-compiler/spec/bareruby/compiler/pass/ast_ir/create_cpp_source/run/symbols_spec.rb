# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:main_source) { files.fetch("main.cpp") }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/symbols", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with symbols whose names a native method reads" do
      let(:fixture) { "symbols_whose_names_native_method_reads" }

      let(:expected_table) { <<~CPP }
        #pragma once
        #include <cstdint>
        namespace BareRuby {
        struct SymbolName {
          const char* bytes;
          uint32_t length;
        };
        extern const SymbolName symbol_names[];
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(uint32_t symbol) {
          const BareRuby::SymbolName& name = BareRuby::symbol_names[symbol];
          std::printf("%u", symbol);
          for (uint32_t index = 0; index < name.length; index++) {
            std::printf(" %d", static_cast<unsigned char>(name.bytes[index]));
          }
          std::printf("\\n");
        }
        uint32_t BareRuby::Object::picked(uint32_t symbol) { return symbol; }
      CPP

      let(:expected_output) { <<~TEXT }
        1 114 101 97 100 121
        1 114 101 97 100 121
        2 34 97 92 10 0 49 195 169
        3 91 93 61
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("symbol_table.hpp")).to eq(expected_table) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a native method that takes a symbol in a program without symbols" do
      let(:fixture) { "native_method_that_takes_symbol_in_program_without_symbols" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with symbols that may be nil" do
      let(:fixture) { "symbols_that_may_be_nil" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Object::show(uint32_t symbol) { std::puts(BareRuby::symbol_names[symbol].bytes); }
      CPP

      let(:expected_output) { <<~TEXT }
        low
        high
        on
        none
        first
        none
        last
        low
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end
  end
end

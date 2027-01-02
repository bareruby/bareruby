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
    let(:fixtures) { File.expand_path("#{fixtures_path}/supers", __dir__) }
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

    context "with supers that pass the parameters, no arguments and other arguments" do
      let(:fixture) { "supers_that_pass_parameters_no_arguments_and_other_arguments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with ifs that return in the arguments of supers" do
      let(:fixture) { "ifs_that_return_in_arguments_of_supers" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers in modules and in methods of a class itself, an integer and nil" do
      let(:fixture) { "supers_in_modules_and_in_methods_of_class_itself" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers used as assigned values, statements, conditions and the value of an expanded block" do
      let(:fixture) { "supers_used_as_values_statements_and_conditions" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a super that calls a method that stores the instance it creates" do
      let(:fixture) { "super_that_calls_method_that_stores_instance_it_creates" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with supers that call native methods" do
      let(:fixture) { "supers_that_call_native_methods" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Pin::add(BareRuby::aot::Pin* self, int32_t a, int32_t b) {
          std::printf("add %d\\n", self->level.value + a + b);
          return a + b;
        }
        void BareRuby::Pin::add_nil(BareRuby::aot::Pin* self, int32_t a) {
          std::printf("add_nil %d\\n", self->level.value + a);
        }
        int32_t BareRuby::Pin::far(int64_t a) { return static_cast<int32_t>(a + 1); }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("add 8\n1\nadd_nil 4\n2\n6\n") }
    end
  end
end

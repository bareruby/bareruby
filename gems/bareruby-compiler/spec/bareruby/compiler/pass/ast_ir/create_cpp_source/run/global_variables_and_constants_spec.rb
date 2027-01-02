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
    let(:fixtures) { File.expand_path("#{fixtures_path}/global_variables_and_constants", __dir__) }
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

    context "with global variables that the top level, a method and the body of a module read and write" do
      let(:fixture) { "global_variables_that_program_reads_and_writes" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with constants assigned at the top level, in bodies and through a class, each read from one place" do
      let(:fixture) { "constants_each_read_from_one_place" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read and an assignment of constants through a method that returns a class or nil" do
      let(:fixture) { "constants_through_method_that_returns_class_or_nil" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of constants that two or three classes assign and that a class and an assignment name" do
      let(:fixture) { "constants_that_two_or_three_classes_assign" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments of nil to the constants of a class and a module between reads of the constants" do
      let(:fixture) { "assignments_of_nil_to_constants" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with class variables that one class assigns and that a class and its superclasses assign" do
      let(:fixture) { "class_variables_of_class_and_its_superclasses" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with or-assignments and and-assignments to constants and class variables as statements and as values" do
      let(:fixture) { "or_assignments_and_and_assignments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an or-assignment in a method of Array to a constant of the class in the array" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Array
          def assign = Primitive.array_element(0)::X ||= 1
        end
        class Foo
        end
        [Foo].assign
        show(Foo::X)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n") }
    end

    context "with ifs that return in the values of assignments and or-assignments to global and class variables" do
      let(:fixture) { "ifs_that_return_in_values_of_assignments" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of a constant through an if that returns" do
      let(:fixture) { "reads_of_constant_through_if_that_returns" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

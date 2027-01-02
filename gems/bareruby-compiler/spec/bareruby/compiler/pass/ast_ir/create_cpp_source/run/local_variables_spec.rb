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
    let(:fixtures) { File.expand_path("#{fixtures_path}/local_variables", __dir__) }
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

    context "with an empty program" do
      let(:fixture) { "empty_program" }

      let(:nilable_text) { <<~CPP }
        #pragma once
        namespace BareRuby {
        template <typename T>
        struct Nilable {
          bool present;
          T value;
          template <typename U>
          explicit operator Nilable<U>() const { return {present, value}; }
        };
        }
      CPP

      let(:exception_text) { <<~CPP }
        #pragma once
        #include <cstddef>
        #include <exception>
        #include <new>
        namespace BareRuby {
        alignas(std::max_align_t) inline unsigned char exception_area[256];
        inline std::size_t exception_top = 0;
        inline const void* handled = nullptr;
        inline const void* current = nullptr;
        // C++ hands the place of the throw to a catch clause, also after a move took the exception elsewhere.
        struct Moved {
          const void* from;
          void* to;
        };
        inline Moved moved{};
        template <typename T>
        T* allocate_exception() {
          std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
          if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
          exception_top = start + sizeof(T);
          if (moved.from == &exception_area[start]) moved = {};
          return new (&exception_area[start]) T{};
        }
        template <typename T>
        T* moved_exception(T* exception) {
          return moved.from == exception ? static_cast<T*>(moved.to) : exception;
        }
        inline void* allocate_exception_bytes(std::size_t size, std::size_t alignment = 1) {
          std::size_t start = (exception_top + alignment - 1) / alignment * alignment;
          if (start > sizeof(exception_area) || size > sizeof(exception_area) - start) std::terminate();
          exception_top = start + size;
          return &exception_area[start];
        }
        struct Handling {
          const void* outer = handled;
          const void* outer_current = current;
          explicit Handling(const void* exception) { handled = current = exception; }
          ~Handling() { handled = outer; current = outer_current; }
        };
        struct Rescued {
          const void* outer = current;
          Rescued() { current = nullptr; }
          ~Rescued() { current = outer; }
        };
        }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp") }
      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("nilable.hpp")).to eq(nilable_text) }
      it { expect(files.fetch("exception.hpp")).to eq(exception_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with locals that hold integer, Float and Bool literals" do
      let(:fixture) { "locals_that_hold_integer_float_and_bool_literals" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with locals that hold nil and values" do
      let(:fixture) { "locals_that_hold_nil_and_values" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments that use the value of another assignment" do
      let(:fixture) { "assignments_that_use_value_of_another_assignment" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments and a return whose values are two statements in parentheses" do
      let(:fixture) { "assignments_and_return_of_two_statements" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

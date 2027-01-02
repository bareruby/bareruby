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
    let(:fixtures) { File.expand_path("#{fixtures_path}/strings", __dir__) }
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

    context "with string literals" do
      let(:fixture) { "string_literals" }

      let(:string_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstddef>
        #include <cstdint>
        #include <cstring>
        namespace BareRuby {
        struct String {
          const char* bytes;
          int32_t length;
        };
        template <std::size_t Count>
        std::size_t joined_length(const std::array<const String*, Count>& parts) {
          std::size_t length = 0;
          for (const String* part : parts) length += part->length;
          return length;
        }
        template <std::size_t Count>
        String join(const std::array<const String*, Count>& parts, void* region) {
          char* bytes = static_cast<char*>(region);
          int32_t length = 0;
          for (const String* part : parts) {
            if (part->length > 0) std::memcpy(bytes + length, part->bytes, part->length);
            length += part->length;
          }
          return {bytes, length};
        }
        template <std::size_t NameLength>
        struct NamedText {
          std::array<char, NameLength + 2 * sizeof(void*) + 6> bytes;
          String string;
          template <typename T>
          String* write(const char* name, T object) {
            std::uintptr_t digits = 0;
            std::memcpy(&digits, &object, sizeof object < sizeof digits ? sizeof object : sizeof digits);
            std::memcpy(&bytes[0], "#<", 2);
            std::memcpy(&bytes[2], name, NameLength);
            std::memcpy(&bytes[NameLength + 2], ":0x", 3);
            for (std::size_t index = bytes.size() - 2; index > NameLength + 4; index--, digits /= 16) {
              bytes[index] = "0123456789abcdef"[digits % 16];
            }
            bytes.back() = '>';
            string = {bytes.data(), static_cast<int32_t>(bytes.size())};
            return &string;
          }
        };
        }
      CPP

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"

        namespace BareRuby::Object {
        void show(::BareRuby::String*);
        bool same_p(::BareRuby::String*, ::BareRuby::String*);
        ::BareRuby::String* echo(::BareRuby::String*);
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%d", text->length);
          for (int32_t index = 0; index < text->length; index++) {
            std::printf(" %d", static_cast<unsigned char>(text->bytes[index]));
          }
          std::printf("\\n");
        }
        bool BareRuby::Object::same_p(BareRuby::String* left, BareRuby::String* right) { return left == right; }
        BareRuby::String* BareRuby::Object::echo(BareRuby::String* text) { return text; }
      CPP

      let(:expected_output) { <<~TEXT }
        8 113 34 92 0 10 49 195 169
        0
        4 98 97 99 107
        5 102 105 120 101 100
        4 110 111 110 101
        4 107 101 112 116
        4 115 97 109 101
        5 111 116 104 101 114
        4 108 97 115 116
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("string.hpp")).to eq(string_text) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an instance variable that holds a string and that a native method reads" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Label
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Label }
          def initialize(text, kind)
            @text = text
            @kind = kind
          end
        end
        Label.new("port", :input).show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"

        namespace BareRuby::aot {
        struct Label {
          ::BareRuby::String* text{};
          uint32_t kind{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "symbol_table.hpp"
        #include <cstdio>
        void BareRuby::Label::show(BareRuby::aot::Label* self) {
          std::printf("%s %s\\n", self->text->bytes, BareRuby::symbol_names[self->kind].bytes);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("port input\n") }
    end

    context "with interpolated strings whose parts have effects" do
      let(:fixture) { "interpolated_strings_whose_parts_have_effects" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%d ", text->length);
          std::fwrite(text->bytes, 1, text->length, stdout);
          std::printf("\\n");
        }
        BareRuby::String* BareRuby::Integer::digit(int32_t value) {
          static const char digits[] = "0123456789";
          static BareRuby::String texts[10];
          texts[value] = {digits + value, 1};
          return &texts[value];
        }
        bool BareRuby::Integer::eq(int32_t left, int32_t right) { return left == right; }
      CPP

      let(:expected_output) { <<~TEXT }
        6 <12
        2>
        1 a
        1 b
        4 a-b2
        1 c
        1 c
        1 d
        3 c2d
        4 [é]
        1 e
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s creates objects" do
      let(:fixture) { "interpolated_value_whose_to_s_creates_objects" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("(ab)\n") }
    end

    context "with an interpolated value whose to_s has a default value" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Integer
          def to_s(text = "ten") = text
        end
        show("#{1}")
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("ten\n") }
    end

    context "with interpolated values whose to_s gives no string" do
      let(:fixture) { "interpolated_values_whose_to_s_gives_no_string" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
        void BareRuby::Object::show_object(BareRuby::String* text) {
          const int digits = 2 * static_cast<int>(sizeof(void*));
          std::printf("%.*s %d\\n", text->length - digits - 1, text->bytes, text->bytes[text->length - 1] == '>');
        }
      CPP

      let(:expected_output) { <<~TEXT }
        #<Integer:0x0000000000000102>
        #<NilClass:0x0000000000000000>
        #<Class:0x0000000000000000>
        a
        #<Pin:0x 1
        #<Board::Led:0x 1
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value of a class without to_s" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
        end
        "<#{Pin.new}>"
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:11: no definition of 'to_s' accepts this call") }
    end

    context "with an interpolated value whose to_s requires an argument" do
      let(:source) { <<~'RUBY' }
        class Integer
          def to_s(base) = ""
        end
        "#{1}"
      RUBY

      let(:message) { "main.rb:4: wrong number of arguments (given 0, expected 1)" }

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with an interpolated value whose to_s fails both for nil and for the other value" do
      let(:source) { <<~'RUBY' }
        class NilClass
          def to_s(base) = ""
        end
        def text(given) = "#{1.5 if given}"
        text(true)
      RUBY

      let(:message) { "main.rb:4: wrong number of arguments (given 0, expected 1)" }

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with interpolated values whose to_s is missing for nil and raises" do
      let(:fixture) { "interpolated_values_whose_to_s_is_missing_for_nil_and_raises" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include "exception.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s %zu\\n", text->length, text->bytes, BareRuby::exception_top);
        }
      CPP

      let(:expected_output) { <<~TEXT }
        a 0
        b 0
        anumberb 0
        a 0
        no number 1
        c 0
        no name 1
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s requires an argument and that may be nil" do
      let(:fixture) { "interpolated_value_whose_to_s_requires_argument" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("none\nno text\n") }
    end
  end
end

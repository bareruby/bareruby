# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:fixtures_path) { "../../../../../../fixtures/bareruby/compiler/pass/ast_ir/create_cpp_source/run" }
    let(:fixtures) { File.expand_path("#{fixtures_path}/moved_strings", __dir__) }
    let(:source) { "#{core_text}#{program_text}" }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    let(:core_text) { <<~RUBY }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class String
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class NilClass
        def nil? = true
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
    RUBY
    let(:native_text) { <<~CPP }
      #include "main.native.hpp"
      #include <cstdio>
      void BareRuby::Object::show(BareRuby::String* text) {
        std::fwrite(text->bytes, 1, text->length, stdout);
        std::printf("\\n");
      }
      BareRuby::String* BareRuby::Integer::digit(int32_t value) {
        static const char digits[] = "0123456789";
        static BareRuby::String texts[10];
        texts[value] = {digits + value, 1};
        return &texts[value];
      }
      int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
      bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with methods that return the strings that they make" do
      let(:fixture) { "methods_that_return_strings_that_they_make" }
      let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }

      let(:string_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstddef>
        #include <cstdint>
        #include <cstring>
        #include "moving.hpp"
        namespace BareRuby {
        struct String : moving::Movable {
          const char* bytes;
          int32_t length;
          String() = default;
          constexpr String(const char* first, int32_t count) : bytes{first}, length{count} {}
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
        inline void visit_reference(String*& reference) {
          if (!moving::current.collecting) {
            if (reference->record != nullptr) reference = static_cast<String*>(reference->record->place);
          } else if (reference->record == nullptr) {
            const bool moves = reference->length > 0 && moving::leaves(reference->bytes);
            if (!moves && !moving::leaves(reference)) return;
            reference->record = moving::add_record(reference);
            if (!moves) return;
            moving::append(const_cast<char*>(reference->bytes), reference->length, moving::run_bytes);
          }
        }
        inline void visit_references(String& string) {
          const moving::Record* bytes = string.record->next;
          if (moving::current.collecting || bytes == nullptr || bytes->run != moving::run_bytes) return;
          string.bytes = static_cast<const char*>(bytes->place);
        }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_source) }
      it { expect(files.fetch("string.hpp")).to eq(string_text) }
      it { is_expected.to eq("n1\nn2\nn1n2\n") }
    end

    context "with a method that stores each string that it makes while a variable keeps the one before" do
      let(:program_text) { <<~'RUBY' }
        class Motor
          attr_reader :name
          def rename(n)
            @name = "m#{n}"
          end
        end
        def run(motor, n)
          old = motor.name
          motor.rename(n)
          show(old) if old
          show(motor.name)
        end
        motor = Motor.new
        motor.rename(1)
        old = motor.name
        run(motor, 2)
        run(motor, 3)
        show(old)
        show(motor.name)
      RUBY

      it { is_expected.to eq("m1\nm2\nm2\nm3\nm1\nm3\n") }
    end

    context "with a recursive method that returns objects with the strings that it makes" do
      let(:program_text) { <<~'RUBY' }
        class Node
          attr_reader :name, :rest
          def initialize(name, rest)
            @name = name
            @rest = rest
          end
        end
        def build(n)
          return nil if n == 0
          Node.new("v#{n}", build(n - 1))
        end
        node = build(4)
        build(9)
        while node
          show(node.name)
          node = node.rest
        end
      RUBY

      it { is_expected.to eq("v4\nv3\nv2\nv1\n") }
    end

    context "with a method that returns an empty string, a literal or a string that it makes" do
      let(:program_text) { <<~'RUBY' }
        def label(n)
          return "#{""}" if n == 0
          return "one" if n == 1
          "#{n}"
        end
        a = label(0)
        b = label(1)
        c = label(2)
        show("[#{a}]")
        show("[#{b}]")
        show("[#{c}]")
      RUBY

      it { is_expected.to eq("[]\n[one]\n[2]\n") }
    end

    context "with a loop that keeps the strings of its runs in objects" do
      let(:program_text) { <<~'RUBY' }
        class Node
          attr_reader :name, :rest
          def initialize(name, rest)
            @name = name
            @rest = rest
          end
        end
        node = nil
        i = 0
        while i < 5
          node = Node.new("v#{i}", node)
          i = i + 1
        end
        while node
          show(node.name)
          node = node.rest
        end
      RUBY

      it { is_expected.to eq("v4\nv3\nv2\nv1\nv0\n") }
    end

    context "with a loop that makes more strings than the stack has room for" do
      let(:program_text) { <<~'RUBY' }
        text = ""
        i = 0
        n = 0
        while i < 1000005
          text = "#{text}x"
          n = n + 1
          if n == 50
            text = ""
            n = 0
          end
          i = i + 1
        end
        show(text)
      RUBY

      it { is_expected.to eq("xxxxx\n") }
    end

    context "with a loop whose condition joins the string of the test before it" do
      let(:program_text) { <<~'RUBY' }
        text = ""
        i = 0
        while (text = "#{text}#{i}"; i < 4)
          i = i + 1
        end
        show(text)
      RUBY

      it { is_expected.to eq("01234\n") }
    end

    context "with a break and a return that take the string of a run out of two loops" do
      let(:program_text) { <<~'RUBY' }
        def label(from)
          text = ""
          while true
            i = from
            text = while true
                     i = i + 1
                     made = "a#{i}"
                     break "#{made}b#{i + 1}" if from == 0
                     return "[c#{from - 1}]"
                   end
            return "c3#{text}"
          end
        end
        show(label(0))
        show(label(1))
      RUBY

      it { is_expected.to eq("c3a1b2\n[c0]\n") }
    end

    context "with a method that calls itself while it keeps the strings of a loop" do
      let(:program_text) { <<~'RUBY' }
        def label(n)
          text = "#{n}"
          i = 0
          while i < n
            i = i + 1
            text = "#{text}#{label(n - i)}" if i < 3
          end
          text
        end
        show(label(3))
      RUBY

      it { is_expected.to eq("3210010\n") }
    end
  end
end

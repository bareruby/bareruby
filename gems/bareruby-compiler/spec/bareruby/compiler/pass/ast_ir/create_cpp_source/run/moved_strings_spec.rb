# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, "native.cpp" => native_text }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", "#{core_text}#{program_text}") }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(converted_ast).run.result }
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
      let(:program_text) { <<~'RUBY' }
        def label(n) = "n#{n}"
        def outer(n) = label(n)
        a = label(1)
        b = outer(2)
        show(a)
        show(b)
        show("#{a}#{b}")
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_7{"n", 1};
        }

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::String* label_1(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
        ::BareRuby::String* outer_2(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
        ::BareRuby::String* label_1(::BareRuby::aot::Object* self_3, ::BareRuby::String* region_4, int32_t n_5) {
          ::BareRuby::moving::Room contents_11{};
          ::BareRuby::String* value_6{};
          int32_t value_8{};
          ::BareRuby::String* text_9{};
          std::array<const ::BareRuby::String*, 2> parts_10{};
          value_8 = n_5;
          text_9 = ::BareRuby::Integer::digit(value_8);
          parts_10 = {&::BareRuby::aot::string_7, text_9};
          if (contents_11.small(::BareRuby::joined_length(parts_10))) contents_11.start = \
        __builtin_alloca(contents_11.grow());
          *region_4 = ::BareRuby::join(parts_10, contents_11.start);
          value_6 = region_4;
          ::BareRuby::moving::leave({contents_11}, value_6, region_4);
          return value_6;
        }
        ::BareRuby::String* outer_2(::BareRuby::aot::Object* self_12, ::BareRuby::String* region_13, int32_t n_14) {
          ::BareRuby::moving::Room contents_17{};
          ::BareRuby::String* value_15{};
          ::BareRuby::String* received_16{};
          received_16 = ::BareRuby::aot::label_1(self_12, region_13, n_14);
          if (contents_17.small()) contents_17.start = __builtin_alloca(contents_17.grow());
          ::BareRuby::moving::receive(contents_17, received_16);
          value_15 = received_16;
          ::BareRuby::moving::leave({contents_17}, value_15, region_13);
          return value_15;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room contents_25{};
            ::BareRuby::moving::Room contents_27{};
            ::BareRuby::aot::Object* self_18{&main_object};
            ::BareRuby::String* a_19{};
            ::BareRuby::String* b_20{};
            ::BareRuby::String* received_24{};
            ::BareRuby::String* received_26{};
            ::BareRuby::String* arg_28{};
            ::BareRuby::String* value_29{};
            ::BareRuby::String* value_30{};
            std::array<const ::BareRuby::String*, 2> parts_31{};
            void* bytes_32{};
            ::BareRuby::String region_21{};
            ::BareRuby::String region_22{};
            ::BareRuby::String region_23{};
            received_24 = ::BareRuby::aot::label_1(self_18, &region_21, 1);
            if (contents_25.small()) contents_25.start = __builtin_alloca(contents_25.grow());
            ::BareRuby::moving::receive(contents_25, received_24);
            a_19 = received_24;
            received_26 = ::BareRuby::aot::outer_2(self_18, &region_22, 2);
            if (contents_27.small()) contents_27.start = __builtin_alloca(contents_27.grow());
            ::BareRuby::moving::receive(contents_27, received_26);
            b_20 = received_26;
            ::BareRuby::Object::show(a_19);
            ::BareRuby::Object::show(b_20);
            value_29 = a_19;
            value_30 = b_20;
            parts_31 = {value_29, value_30};
            bytes_32 = __builtin_alloca(::BareRuby::joined_length(parts_31));
            region_23 = ::BareRuby::join(parts_31, bytes_32);
            arg_28 = &region_23;
            ::BareRuby::Object::show(arg_28);
          }
        }
      CPP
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
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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

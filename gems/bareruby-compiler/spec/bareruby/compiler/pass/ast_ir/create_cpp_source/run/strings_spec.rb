# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateCppSource do
  include CppCompiler

  describe "#run" do
    subject(:files) { described_class.new(bareruby_ast).run.result }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(converted_ast).run.result }

    context "with string literals" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :same?, function: :same_p, returns: Bool, parameters: { left: String, right: String }
          Primitive.native_def :echo, function: :echo, returns: String, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Memo
          def initialize(text)
            @text = text if text
          end
          def text = @text
        end
        def fixed = "fixed"
        def pick(wanted) = (fixed if wanted)
        show("q\"\\\0\n1é")
        show("")
        show(echo("back"))
        show(pick(true) || "none")
        show(pick(false) || "none")
        show(Memo.new("kept").text || "none")
        def tag(_value) = "tag"
        show("same") if same?(tag(1), tag(1.5))
        show("other") unless same?("fixed", "fixed")
        "unused"
        show("last") if "always"
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_15{"fixed", 5};
        const ::BareRuby::String string_20{"tag", 3};
        const ::BareRuby::String string_25{"q\042\134\000\0121\303\251", 8};
        const ::BareRuby::String string_26{"", 0};
        const ::BareRuby::String string_27{"back", 4};
        const ::BareRuby::String string_28{"none", 4};
        const ::BareRuby::String string_30{"none", 4};
        const ::BareRuby::String string_32{"none", 4};
        const ::BareRuby::String string_33{"kept", 4};
        const ::BareRuby::String string_37{"same", 4};
        const ::BareRuby::String string_38{"fixed", 5};
        const ::BareRuby::String string_39{"fixed", 5};
        const ::BareRuby::String string_40{"other", 5};
        const ::BareRuby::String string_41{"unused", 6};
        const ::BareRuby::String string_42{"last", 4};
        }

        namespace BareRuby::aot {
        struct Memo_1;
        struct Object {};
        struct Memo_1 {
          ::BareRuby::String* text{};
        };
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
        ::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
        ::BareRuby::String* text_4(::BareRuby::aot::Memo_1*);
        ::BareRuby::String* fixed_5(::BareRuby::aot::Object*);
        ::BareRuby::String* pick_6(::BareRuby::aot::Object*, bool);
        ::BareRuby::String* tag_7(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::String* tag_8(::BareRuby::aot::Object*, float);
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_9, ::BareRuby::String* forwarded_10) {
          *region_9 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_3(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1* self_11, ::BareRuby::String* text_12) {
          return (self_11->text = text_12);
        }
        ::BareRuby::String* text_4(::BareRuby::aot::Memo_1* self_13) {
          return self_13->text;
        }
        ::BareRuby::String* fixed_5(::BareRuby::aot::Object* self_14) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_15);
        }
        ::BareRuby::String* pick_6(::BareRuby::aot::Object* self_16, bool wanted_17) {
          if (wanted_17) {
            return ::BareRuby::aot::fixed_5(self_16);
          } else {
            return nullptr;
          }
        }
        ::BareRuby::String* tag_7(::BareRuby::aot::Object* self_18, int32_t _value_19) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        ::BareRuby::String* tag_8(::BareRuby::aot::Object* self_21, float _value_22) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_23{&main_object};
            ::BareRuby::String* left_29{};
            ::BareRuby::String* left_31{};
            ::BareRuby::String* left_34{};
            ::BareRuby::String* arg_35{};
            ::BareRuby::String* arg_36{};
            ::BareRuby::aot::Memo_1 region_24{};
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_25));
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
            ::BareRuby::Object::show(::BareRuby::Object::echo(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27)));
            ::BareRuby::Object::show(((left_29 = ::BareRuby::aot::pick_6(self_23, true)) != nullptr ? left_29 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_28)));
            ::BareRuby::Object::show(((left_31 = ::BareRuby::aot::pick_6(self_23, false)) != nullptr ? left_31 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_30)));
            ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::text_4(::BareRuby::aot::new_2(&region_24, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_33)))) != nullptr ? left_34 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32)));
            if ((arg_35 = ::BareRuby::aot::tag_7(self_23, 1), arg_36 = ::BareRuby::aot::tag_8(self_23, 1.5f), ::BareRuby::Object::same_p(arg_35, arg_36))) {
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_37));
            }
            if (::BareRuby::Object::same_p(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_38), const_cast<::BareRuby::String*>(&::BareRuby::aot::string_39))) {
            } else {
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
            }
            const_cast<::BareRuby::String*>(&::BareRuby::aot::string_41);
            ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_42));
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Integer
          Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
          Primitive.native_def :==, function: :eq, returns: Bool, parameters: { self: Int, other: Int }
        end
        class NilClass
          def to_s = ""
        end
        def step(text)
          show(text)
          text
        end
        def leave(number)
          show("#{step("c")}#{return if number == 1; number}#{step("d")}")
        end
        a = 1
        show("<#{a}#{a = 2; a}\n#{a}>")
        show("#{step("a")}-#{"#{step("b")}#{a}"}")
        leave(1)
        leave(2)
        b = nil
        b = 3 if a == 1
        show("[#{b}#{}#{"é"}]")
        "#{step("e")}"
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_4{"", 0};
        const ::BareRuby::String string_12{"c", 1};
        const ::BareRuby::String string_16{"d", 1};
        const ::BareRuby::String string_27{"<", 1};
        const ::BareRuby::String string_32{"\012", 1};
        const ::BareRuby::String string_35{">", 1};
        const ::BareRuby::String string_40{"a", 1};
        const ::BareRuby::String string_41{"-", 1};
        const ::BareRuby::String string_44{"b", 1};
        const ::BareRuby::String string_53{"[", 1};
        const ::BareRuby::String string_58{"\303\251", 2};
        const ::BareRuby::String string_59{"]", 1};
        const ::BareRuby::String string_63{"e", 1};
        }

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::String* to_s_1();
        ::BareRuby::String* step_2(::BareRuby::aot::Object*, ::BareRuby::String*);
        void leave_3(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::String* to_s_1() {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_4);
        }
        ::BareRuby::String* step_2(::BareRuby::aot::Object* self_5, ::BareRuby::String* text_6) {
          ::BareRuby::Object::show(text_6);
          return text_6;
        }
        void leave_3(::BareRuby::aot::Object* self_7, int32_t number_8) {
          ::BareRuby::String* arg_10{};
          ::BareRuby::String* value_11{};
          int32_t value_13{};
          ::BareRuby::String* text_14{};
          ::BareRuby::String* value_15{};
          std::array<const ::BareRuby::String*, 3> parts_17{};
          void* bytes_18{};
          ::BareRuby::String region_9{};
          value_11 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_12));
          if (::BareRuby::Integer::eq(number_8, 1)) {
            return;
          }
          value_13 = number_8;
          text_14 = ::BareRuby::Integer::digit(value_13);
          value_15 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_16));
          parts_17 = {value_11, text_14, value_15};
          bytes_18 = __builtin_alloca(::BareRuby::joined_length(parts_17));
          region_9 = ::BareRuby::join(parts_17, bytes_18);
          arg_10 = &region_9;
          ::BareRuby::Object::show(arg_10);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_19{&main_object};
            int32_t a_20{};
            ::BareRuby::Nilable<int32_t> b_21{};
            ::BareRuby::String* arg_26{};
            int32_t value_28{};
            ::BareRuby::String* text_29{};
            int32_t value_30{};
            ::BareRuby::String* text_31{};
            int32_t value_33{};
            ::BareRuby::String* text_34{};
            std::array<const ::BareRuby::String*, 6> parts_36{};
            void* bytes_37{};
            ::BareRuby::String* arg_38{};
            ::BareRuby::String* value_39{};
            ::BareRuby::String* value_42{};
            ::BareRuby::String* value_43{};
            int32_t value_45{};
            ::BareRuby::String* text_46{};
            ::BareRuby::String region_47{};
            std::array<const ::BareRuby::String*, 2> parts_48{};
            void* bytes_49{};
            std::array<const ::BareRuby::String*, 3> parts_50{};
            void* bytes_51{};
            ::BareRuby::String* arg_52{};
            ::BareRuby::Nilable<int32_t> value_54{};
            ::BareRuby::String* text_55{};
            ::BareRuby::String* text_56{};
            ::BareRuby::String* value_57{};
            std::array<const ::BareRuby::String*, 5> parts_60{};
            void* bytes_61{};
            ::BareRuby::String* value_62{};
            ::BareRuby::String region_22{};
            ::BareRuby::String region_23{};
            ::BareRuby::String region_24{};
            ::BareRuby::String region_25{};
            a_20 = 1;
            value_28 = a_20;
            text_29 = ::BareRuby::Integer::digit(value_28);
            a_20 = 2;
            value_30 = a_20;
            text_31 = ::BareRuby::Integer::digit(value_30);
            value_33 = a_20;
            text_34 = ::BareRuby::Integer::digit(value_33);
            parts_36 = {&::BareRuby::aot::string_27, text_29, text_31, &::BareRuby::aot::string_32, text_34, &::BareRuby::aot::string_35};
            bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
            region_22 = ::BareRuby::join(parts_36, bytes_37);
            arg_26 = &region_22;
            ::BareRuby::Object::show(arg_26);
            value_39 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
            value_43 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_44));
            value_45 = a_20;
            text_46 = ::BareRuby::Integer::digit(value_45);
            parts_48 = {value_43, text_46};
            bytes_49 = __builtin_alloca(::BareRuby::joined_length(parts_48));
            region_47 = ::BareRuby::join(parts_48, bytes_49);
            value_42 = &region_47;
            parts_50 = {value_39, &::BareRuby::aot::string_41, value_42};
            bytes_51 = __builtin_alloca(::BareRuby::joined_length(parts_50));
            region_23 = ::BareRuby::join(parts_50, bytes_51);
            arg_38 = &region_23;
            ::BareRuby::Object::show(arg_38);
            ::BareRuby::aot::leave_3(self_19, 1);
            ::BareRuby::aot::leave_3(self_19, 2);
            b_21 = ::BareRuby::Nilable<int32_t>{};
            if (::BareRuby::Integer::eq(a_20, 1)) {
              b_21 = ::BareRuby::Nilable<int32_t>{true, 3};
            }
            value_54 = b_21;
            text_55 = (value_54.present ? ::BareRuby::Integer::digit(value_54.value) : ::BareRuby::aot::to_s_1());
            text_56 = ::BareRuby::aot::to_s_1();
            value_57 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_58);
            parts_60 = {&::BareRuby::aot::string_53, text_55, text_56, value_57, &::BareRuby::aot::string_59};
            bytes_61 = __builtin_alloca(::BareRuby::joined_length(parts_60));
            region_24 = ::BareRuby::join(parts_60, bytes_61);
            arg_52 = &region_24;
            ::BareRuby::Object::show(arg_52);
            value_62 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_63));
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s creates objects" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Unit
          def initialize(text)
            @text = text
          end
          def text = @text
        end
        class Pin
          def initialize(name)
            @name = name
          end
          def to_s = Unit.new(@name).text || ""
        end
        show("(#{Pin.new("a")}#{Pin.new("b")})")
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_21{"", 0};
        const ::BareRuby::String string_25{"(", 1};
        const ::BareRuby::String string_27{"a", 1};
        const ::BareRuby::String string_32{"b", 1};
        const ::BareRuby::String string_36{")", 1};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct Unit_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::String* name{};
        };
        struct Unit_2 {
          ::BareRuby::String* text{};
        };
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
        ::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
        ::BareRuby::String* text_6(::BareRuby::aot::Unit_2*);
        ::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Unit_2*);
        ::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_9, ::BareRuby::String* forwarded_10) {
          *region_9 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_7(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2* region_11, ::BareRuby::String* forwarded_12) {
          *region_11 = ::BareRuby::aot::Unit_2{};
          ::BareRuby::aot::initialize_5(region_11, forwarded_12);
          return region_11;
        }
        ::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2* self_13, ::BareRuby::String* text_14) {
          return (self_13->text = text_14);
        }
        ::BareRuby::String* text_6(::BareRuby::aot::Unit_2* self_15) {
          return self_15->text;
        }
        ::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1* self_16, ::BareRuby::String* name_17) {
          return (self_16->name = name_17);
        }
        ::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1* self_18, ::BareRuby::aot::Unit_2* region_19) {
          ::BareRuby::String* left_20{};
          if ((left_20 = ::BareRuby::aot::text_6(::BareRuby::aot::new_4(region_19, self_18->name))) != nullptr) {
            return left_20;
          } else {
            return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_21);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::String* arg_24{};
            ::BareRuby::aot::Pin_1* value_26{};
            ::BareRuby::aot::Pin_1 region_28{};
            ::BareRuby::String* text_29{};
            ::BareRuby::aot::Unit_2 region_30{};
            ::BareRuby::aot::Pin_1* value_31{};
            ::BareRuby::aot::Pin_1 region_33{};
            ::BareRuby::String* text_34{};
            ::BareRuby::aot::Unit_2 region_35{};
            std::array<const ::BareRuby::String*, 4> parts_37{};
            void* bytes_38{};
            ::BareRuby::String region_23{};
            value_26 = ::BareRuby::aot::new_3(&region_28, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27));
            text_29 = ::BareRuby::aot::to_s_8(value_26, &region_30);
            value_31 = ::BareRuby::aot::new_3(&region_33, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32));
            text_34 = ::BareRuby::aot::to_s_8(value_31, &region_35);
            parts_37 = {&::BareRuby::aot::string_25, text_29, text_34, &::BareRuby::aot::string_36};
            bytes_38 = __builtin_alloca(::BareRuby::joined_length(parts_37));
            region_23 = ::BareRuby::join(parts_37, bytes_38);
            arg_24 = &region_23;
            ::BareRuby::Object::show(arg_24);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :show_object, function: :show_object, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          def to_s = nil
        end
        class NilClass
          def to_s = 7
        end
        class Pin
          def initialize(name)
            @name = name if name
          end
          def to_s = @name
          def self.to_s = :pin
        end
        module Board
          class Led
            def to_s = 2.5
          end
        end
        show("#{258}")
        show("#{nil}")
        show("#{Pin}")
        show("#{Pin.new("a")}")
        show_object("#{Pin.new(nil)}")
        show_object("#{Board::Led.new}")
      RUBY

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

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"pin", 3},
        };

        namespace BareRuby::aot {
        const ::BareRuby::String string_50{"a", 1};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct Led_2;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::String* name{};
        };
        struct Led_2 {};
        void initialize_3(::BareRuby::aot::Led_2*);
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1*);
        ::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2*);
        void to_s_7(int32_t);
        int32_t to_s_8();
        ::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
        void initialize_10(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1*);
        uint32_t to_s_12();
        float to_s_13(::BareRuby::aot::Led_2*);
        void initialize_3(::BareRuby::aot::Led_2* self_14) {
        }
        ::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1* region_15, ::BareRuby::String* forwarded_16) {
          *region_15 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_9(region_15, forwarded_16);
          return region_15;
        }
        ::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1* region_17) {
          *region_17 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_10(region_17);
          return region_17;
        }
        ::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2* region_18) {
          *region_18 = ::BareRuby::aot::Led_2{};
          ::BareRuby::aot::initialize_3(region_18);
          return region_18;
        }
        void to_s_7(int32_t self_19) {
        }
        int32_t to_s_8() {
          return 7;
        }
        ::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1* self_20, ::BareRuby::String* name_21) {
          return (self_20->name = name_21);
        }
        void initialize_10(::BareRuby::aot::Pin_1* self_22) {
        }
        ::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1* self_23) {
          return self_23->name;
        }
        uint32_t to_s_12() {
          return 1u;
        }
        float to_s_13(::BareRuby::aot::Led_2* self_24) {
          return 2.5f;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::String* arg_32{};
            int32_t value_33{};
            ::BareRuby::String* text_34{};
            ::BareRuby::NamedText<7> named_35{};
            std::array<const ::BareRuby::String*, 1> parts_36{};
            void* bytes_37{};
            ::BareRuby::String* arg_38{};
            ::BareRuby::String* text_39{};
            ::BareRuby::NamedText<8> named_40{};
            std::array<const ::BareRuby::String*, 1> parts_41{};
            void* bytes_42{};
            ::BareRuby::String* arg_43{};
            ::BareRuby::String* text_44{};
            ::BareRuby::NamedText<5> named_45{};
            std::array<const ::BareRuby::String*, 1> parts_46{};
            void* bytes_47{};
            ::BareRuby::String* arg_48{};
            ::BareRuby::aot::Pin_1* value_49{};
            ::BareRuby::aot::Pin_1 region_51{};
            ::BareRuby::String* text_52{};
            ::BareRuby::NamedText<3> named_53{};
            ::BareRuby::String* given_54{};
            std::array<const ::BareRuby::String*, 1> parts_55{};
            void* bytes_56{};
            ::BareRuby::String* arg_57{};
            ::BareRuby::aot::Pin_1* value_58{};
            ::BareRuby::aot::Pin_1 region_59{};
            ::BareRuby::String* text_60{};
            ::BareRuby::NamedText<3> named_61{};
            ::BareRuby::String* given_62{};
            std::array<const ::BareRuby::String*, 1> parts_63{};
            void* bytes_64{};
            ::BareRuby::String* arg_65{};
            ::BareRuby::aot::Led_2* value_66{};
            ::BareRuby::aot::Led_2 region_67{};
            ::BareRuby::String* text_68{};
            ::BareRuby::NamedText<10> named_69{};
            std::array<const ::BareRuby::String*, 1> parts_70{};
            void* bytes_71{};
            ::BareRuby::String region_26{};
            ::BareRuby::String region_27{};
            ::BareRuby::String region_28{};
            ::BareRuby::String region_29{};
            ::BareRuby::String region_30{};
            ::BareRuby::String region_31{};
            value_33 = 258;
            text_34 = (::BareRuby::aot::to_s_7(value_33), named_35.write("Integer", value_33));
            parts_36 = {text_34};
            bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
            region_26 = ::BareRuby::join(parts_36, bytes_37);
            arg_32 = &region_26;
            ::BareRuby::Object::show(arg_32);
            text_39 = (::BareRuby::aot::to_s_8(), named_40.write("NilClass", nullptr));
            parts_41 = {text_39};
            bytes_42 = __builtin_alloca(::BareRuby::joined_length(parts_41));
            region_27 = ::BareRuby::join(parts_41, bytes_42);
            arg_38 = &region_27;
            ::BareRuby::Object::show(arg_38);
            text_44 = (::BareRuby::aot::to_s_12(), named_45.write("Class", nullptr));
            parts_46 = {text_44};
            bytes_47 = __builtin_alloca(::BareRuby::joined_length(parts_46));
            region_28 = ::BareRuby::join(parts_46, bytes_47);
            arg_43 = &region_28;
            ::BareRuby::Object::show(arg_43);
            value_49 = ::BareRuby::aot::new_4(&region_51, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
            text_52 = ((given_54 = ::BareRuby::aot::to_s_11(value_49)) != nullptr ? given_54 : named_53.write("Pin", value_49));
            parts_55 = {text_52};
            bytes_56 = __builtin_alloca(::BareRuby::joined_length(parts_55));
            region_29 = ::BareRuby::join(parts_55, bytes_56);
            arg_48 = &region_29;
            ::BareRuby::Object::show(arg_48);
            value_58 = ::BareRuby::aot::new_5(&region_59);
            text_60 = ((given_62 = ::BareRuby::aot::to_s_11(value_58)) != nullptr ? given_62 : named_61.write("Pin", value_58));
            parts_63 = {text_60};
            bytes_64 = __builtin_alloca(::BareRuby::joined_length(parts_63));
            region_30 = ::BareRuby::join(parts_63, bytes_64);
            arg_57 = &region_30;
            ::BareRuby::Object::show_object(arg_57);
            value_66 = ::BareRuby::aot::new_6(&region_67);
            text_68 = (::BareRuby::aot::to_s_13(value_66), named_69.write("Board::Led", value_66));
            parts_70 = {text_68};
            bytes_71 = __builtin_alloca(::BareRuby::joined_length(parts_70));
            region_31 = ::BareRuby::join(parts_70, bytes_71);
            arg_65 = &region_31;
            ::BareRuby::Object::show_object(arg_65);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          def to_s = "number"
        end
        class Pin
          def to_s = Primitive.raise_exception(NameError)
        end
        def step(text)
          show(text)
          text
        end
        def number(given)
          value = (3 if given)
          show("#{step("a")}#{value}#{step("b")}")
        rescue NoMethodError
          show("no number")
        end
        def pin
          show("#{step("c")}#{Pin.new}#{step("d")}")
        rescue NameError
          show("no name")
        end
        number(true)
        number(false)
        pin
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_20{"number", 6};
        const ::BareRuby::String string_31{"a", 1};
        const ::BareRuby::String string_35{"b", 1};
        const ::BareRuby::String string_40{"no number", 9};
        const ::BareRuby::String string_45{"c", 1};
        const ::BareRuby::String string_50{"no name", 7};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct NameError_2;
        struct NoMethodError_3;
        struct Object {};
        struct Pin_1 {};
        struct NameError_2 {};
        struct NoMethodError_3 {};
        [[noreturn]] void fail_NoMethodError_4();
        void initialize_5(::BareRuby::aot::Pin_1*);
        void initialize_6(::BareRuby::aot::NameError_2*);
        void initialize_7(::BareRuby::aot::NoMethodError_3*);
        ::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_9(int32_t);
        [[noreturn]] void to_s_10(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* step_11(::BareRuby::aot::Object*, ::BareRuby::String*);
        void number_12(::BareRuby::aot::Object*, bool);
        void pin_13(::BareRuby::aot::Object*);
        [[noreturn]] void fail_NoMethodError_4() {
          ::BareRuby::aot::NoMethodError_3* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_3>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_7(region_14);
          throw region_14;
        }
        void initialize_5(::BareRuby::aot::Pin_1* self_15) {
        }
        void initialize_6(::BareRuby::aot::NameError_2* self_16) {
        }
        void initialize_7(::BareRuby::aot::NoMethodError_3* self_17) {
        }
        ::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1* region_18) {
          *region_18 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_5(region_18);
          return region_18;
        }
        ::BareRuby::String* to_s_9(int32_t self_19) {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
        }
        [[noreturn]] void to_s_10(::BareRuby::aot::Pin_1* self_21) {
          ::BareRuby::aot::NameError_2* region_22 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_22);
          throw region_22;
        }
        ::BareRuby::String* step_11(::BareRuby::aot::Object* self_23, ::BareRuby::String* text_24) {
          ::BareRuby::Object::show(text_24);
          return text_24;
        }
        void number_12(::BareRuby::aot::Object* self_25, bool given_26) {
          ::BareRuby::Nilable<int32_t> value_27{};
          ::BareRuby::String* arg_29{};
          ::BareRuby::String* value_30{};
          ::BareRuby::Nilable<int32_t> value_32{};
          ::BareRuby::String* text_33{};
          ::BareRuby::String* value_34{};
          std::array<const ::BareRuby::String*, 3> parts_36{};
          void* bytes_37{};
          {
            const std::size_t top_41 = ::BareRuby::exception_top;
            try {
              ::BareRuby::String region_28{};
              if (given_26) {
                value_27 = ::BareRuby::Nilable<int32_t>{true, 3};
              } else {
                value_27 = ::BareRuby::Nilable<int32_t>{};
              }
              value_30 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_31));
              value_32 = value_27;
              text_33 = (value_32.present ? ::BareRuby::aot::to_s_9(value_32.value) : (::BareRuby::aot::fail_NoMethodError_4(), nullptr));
              value_34 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_35));
              parts_36 = {value_30, text_33, value_34};
              bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
              region_28 = ::BareRuby::join(parts_36, bytes_37);
              arg_29 = &region_28;
              ::BareRuby::Object::show(arg_29);
            } catch (::BareRuby::aot::NoMethodError_3* exception_38) {
              ::BareRuby::Handling handling_39{exception_38};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
              ::BareRuby::exception_top = top_41;
            }
          }
        }
        void pin_13(::BareRuby::aot::Object* self_42) {
          ::BareRuby::String* value_44{};
          ::BareRuby::aot::Pin_1* value_46{};
          ::BareRuby::aot::Pin_1 region_47{};
          {
            const std::size_t top_51 = ::BareRuby::exception_top;
            try {
              ::BareRuby::String region_43{};
              value_44 = ::BareRuby::aot::step_11(self_42, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_45));
              value_46 = ::BareRuby::aot::new_8(&region_47);
              (::BareRuby::aot::to_s_10(value_46), nullptr);
            } catch (::BareRuby::aot::NameError_2* exception_48) {
              ::BareRuby::Handling handling_49{exception_48};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
              ::BareRuby::exception_top = top_51;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_52{&main_object};
              ::BareRuby::aot::number_12(self_52, true);
              ::BareRuby::aot::number_12(self_52, false);
              ::BareRuby::aot::pin_13(self_52);
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with an interpolated value whose to_s requires an argument and that may be nil" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ArgumentError < StandardError
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NilClass
          def to_s = "none"
        end
        class Pin
          def to_s(base) = "pin"
        end
        def pin(given)
          value = (Pin.new if given)
          show("#{value}")
        rescue ArgumentError
          show("no text")
        end
        pin(false)
        pin(true)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_13{"none", 4};
        const ::BareRuby::String string_26{"no text", 7};
        }

        namespace BareRuby::aot {
        struct Pin_1;
        struct ArgumentError_2;
        struct Object {};
        struct Pin_1 {};
        struct ArgumentError_2 {};
        [[noreturn]] void fail_ArgumentError_3();
        void initialize_4(::BareRuby::aot::Pin_1*);
        void initialize_5(::BareRuby::aot::ArgumentError_2*);
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
        ::BareRuby::String* to_s_7();
        void pin_8(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_ArgumentError_3() {
          ::BareRuby::aot::ArgumentError_2* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_5(region_9);
          throw region_9;
        }
        void initialize_4(::BareRuby::aot::Pin_1* self_10) {
        }
        void initialize_5(::BareRuby::aot::ArgumentError_2* self_11) {
        }
        ::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_12) {
          *region_12 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_4(region_12);
          return region_12;
        }
        ::BareRuby::String* to_s_7() {
          return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_13);
        }
        void pin_8(::BareRuby::aot::Object* self_14, bool given_15) {
          ::BareRuby::aot::Pin_1* value_16{};
          ::BareRuby::String* arg_19{};
          ::BareRuby::aot::Pin_1* value_20{};
          ::BareRuby::String* text_21{};
          std::array<const ::BareRuby::String*, 1> parts_22{};
          void* bytes_23{};
          {
            const std::size_t top_27 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Pin_1 region_17{};
              ::BareRuby::String region_18{};
              if (given_15) {
                value_16 = ::BareRuby::aot::new_6(&region_17);
              } else {
                value_16 = nullptr;
              }
              value_20 = value_16;
              text_21 = (value_20 != nullptr ? (::BareRuby::aot::fail_ArgumentError_3(), nullptr) : ::BareRuby::aot::to_s_7());
              parts_22 = {text_21};
              bytes_23 = __builtin_alloca(::BareRuby::joined_length(parts_22));
              region_18 = ::BareRuby::join(parts_22, bytes_23);
              arg_19 = &region_18;
              ::BareRuby::Object::show(arg_19);
            } catch (::BareRuby::aot::ArgumentError_2* exception_24) {
              ::BareRuby::Handling handling_25{exception_24};
              ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
              ::BareRuby::exception_top = top_27;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_28{&main_object};
              ::BareRuby::aot::pin_8(self_28, false);
              ::BareRuby::aot::pin_8(self_28, true);
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) {
          std::printf("%.*s\\n", text->length, text->bytes);
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("none\nno text\n") }
    end
  end
end

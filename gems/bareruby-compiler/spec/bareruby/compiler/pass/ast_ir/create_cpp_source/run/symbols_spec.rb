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

    context "with symbols whose names a native method reads" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
          Primitive.native_def :picked, function: :picked, returns: Symbol, parameters: { symbol: Symbol }
        end
        def pick(first) = first ? :ready : :"\"a\\\n\0001é"
        kept = :ready
        show(kept)
        show(pick(true))
        show(pick(false))
        show(picked(:[]=))
      RUBY

      let(:expected_text) { <<~'CPP' }
        #include <cstdint>
        #include "nilable.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"ready", 5},
          {"\042a\134\012\0001\303\251", 8},
          {"[]=", 3},
        };

        namespace BareRuby::aot {
        struct Object {};
        uint32_t pick_1(::BareRuby::aot::Object*, bool);
        uint32_t pick_1(::BareRuby::aot::Object* self_2, bool first_3) {
          if (first_3) {
            return 1u;
          } else {
            return 2u;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            uint32_t kept_5{};
            kept_5 = 1u;
            ::BareRuby::Object::show(kept_5);
            ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, true));
            ::BareRuby::Object::show(::BareRuby::aot::pick_1(self_4, false));
            ::BareRuby::Object::show(::BareRuby::Object::picked(3u));
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("symbol_table.hpp")).to eq(expected_table) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with a native method that takes a symbol in a program without symbols" do
      let(:source) { <<~RUBY }
        class Symbol
          Primitive.native_def :==, function: :eq_ovl_symbol, returns: Bool, parameters: { self: Symbol, other: Symbol }
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
        };

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_1{&main_object};
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with symbols that may be nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Memo
          def initialize(mode)
            @mode = mode if mode
          end
          def mode = @mode
        end
        def low(wanted) = (:low if wanted)
        def mode_of(symbol) = Memo.new(symbol).mode || :none
        show(low(true) || :high)
        show(low(false) || :high)
        show(mode_of(:on))
        show(mode_of(nil))
        list = [:first, nil]
        show(list[0] || :none)
        show(list[1] || :none)
        last = nil
        last ||= :last
        show(last)
        last = nil
        last ||= low(true)
        show(last) if last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "symbol_table.hpp"
        #include "main.native.hpp"

        const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
          {"", 0},
          {"low", 3},
          {"none", 4},
          {"high", 4},
          {"on", 2},
          {"first", 5},
          {"last", 4},
        };

        namespace BareRuby::aot {
        struct Memo_1;
        struct Object {};
        struct Memo_1 {
          uint32_t mode{};
        };
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, uint32_t);
        ::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1*);
        uint32_t aref_4(::BareRuby::Array<uint32_t>*, int32_t);
        uint32_t initialize_5(::BareRuby::aot::Memo_1*, uint32_t);
        void initialize_6(::BareRuby::aot::Memo_1*);
        uint32_t mode_7(::BareRuby::aot::Memo_1*);
        uint32_t low_8(::BareRuby::aot::Object*, bool);
        uint32_t mode_of_9(::BareRuby::aot::Object*, uint32_t);
        uint32_t mode_of_10(::BareRuby::aot::Object*);
        ::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_11, uint32_t forwarded_12) {
          *region_11 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_5(region_11, forwarded_12);
          return region_11;
        }
        ::BareRuby::aot::Memo_1* new_3(::BareRuby::aot::Memo_1* region_13) {
          *region_13 = ::BareRuby::aot::Memo_1{};
          ::BareRuby::aot::initialize_6(region_13);
          return region_13;
        }
        uint32_t aref_4(::BareRuby::Array<uint32_t>* self_14, int32_t index_15) {
          uint32_t* element_16{};
          return (element_16 = self_14->at(index_15), element_16 != nullptr ? *element_16 : uint32_t{});
        }
        uint32_t initialize_5(::BareRuby::aot::Memo_1* self_17, uint32_t mode_18) {
          return (self_17->mode = mode_18);
        }
        void initialize_6(::BareRuby::aot::Memo_1* self_19) {
        }
        uint32_t mode_7(::BareRuby::aot::Memo_1* self_20) {
          return self_20->mode;
        }
        uint32_t low_8(::BareRuby::aot::Object* self_21, bool wanted_22) {
          if (wanted_22) {
            return 1u;
          } else {
            return uint32_t{};
          }
        }
        uint32_t mode_of_9(::BareRuby::aot::Object* self_23, uint32_t symbol_24) {
          ::BareRuby::aot::Memo_1 region_25{};
          uint32_t left_26{};
          if ((left_26 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_2(&region_25, symbol_24))) != 0) {
            return left_26;
          } else {
            return 2u;
          }
        }
        uint32_t mode_of_10(::BareRuby::aot::Object* self_27) {
          ::BareRuby::aot::Memo_1 region_28{};
          uint32_t left_29{};
          if ((left_29 = ::BareRuby::aot::mode_7(::BareRuby::aot::new_3(&region_28))) != 0) {
            return left_29;
          } else {
            return 2u;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_30{&main_object};
            ::BareRuby::Array<uint32_t>* list_31{};
            uint32_t last_32{};
            uint32_t left_34{};
            uint32_t left_35{};
            uint32_t left_36{};
            uint32_t left_37{};
            uint32_t arg_38{};
            uint32_t arg_39{};
            ::BareRuby::ArrayRegion<uint32_t, 2> region_33{};
            ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::low_8(self_30, true)) != 0 ? left_34 : 3u));
            ::BareRuby::Object::show(((left_35 = ::BareRuby::aot::low_8(self_30, false)) != 0 ? left_35 : 3u));
            ::BareRuby::Object::show(::BareRuby::aot::mode_of_9(self_30, 4u));
            ::BareRuby::Object::show(::BareRuby::aot::mode_of_10(self_30));
            list_31 = region_33.assign({5u, uint32_t{}});
            ::BareRuby::Object::show(((left_36 = ::BareRuby::aot::aref_4(list_31, 0)) != 0 ? left_36 : 2u));
            ::BareRuby::Object::show(((left_37 = ::BareRuby::aot::aref_4(list_31, 1)) != 0 ? left_37 : 2u));
            last_32 = uint32_t{};
            last_32 = 6u;
            (arg_38 = last_32, (arg_38 != 0 ? static_cast<void>(::BareRuby::Object::show(arg_38)) : std::terminate()));
            last_32 = uint32_t{};
            last_32 = ::BareRuby::aot::low_8(self_30, true);
            if (last_32 != 0) {
              (arg_39 = last_32, (arg_39 != 0 ? static_cast<void>(::BareRuby::Object::show(arg_39)) : std::terminate()));
            }
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end
  end
end

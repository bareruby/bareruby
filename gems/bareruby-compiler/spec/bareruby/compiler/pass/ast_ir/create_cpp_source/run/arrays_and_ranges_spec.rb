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

    context "with ranges with both ends, without an end, with nil as an end and without a beginning" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          attr_reader :begin, :end
          def exclude_end? = @exclude_end
        end
        def first(range) = range.begin
        a = 1..2.5
        b = first(a)
        c = a.end
        d = (3...)
        e = d.exclude_end?
        f = (3..nil).begin
        g = (..4).end
        h = (i = 5; i)..6
        j = h.end
        k = d.end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Range_2;
        struct Range_3;
        struct Range_4;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          float end{};
          bool exclude_end{};
        };
        struct Range_2 {
          int32_t begin{};
          bool exclude_end{};
        };
        struct Range_3 {
          int32_t end{};
          bool exclude_end{};
        };
        struct Range_4 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t begin_5(::BareRuby::aot::Range_1*);
        int32_t begin_6(::BareRuby::aot::Range_2*);
        float end_7(::BareRuby::aot::Range_1*);
        int32_t end_8(::BareRuby::aot::Range_3*);
        int32_t end_9(::BareRuby::aot::Range_4*);
        void end_10(::BareRuby::aot::Range_2*);
        bool exclude_end_p_11(::BareRuby::aot::Range_2*);
        int32_t first_12(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*);
        int32_t begin_5(::BareRuby::aot::Range_1* self_13) {
          return self_13->begin;
        }
        int32_t begin_6(::BareRuby::aot::Range_2* self_14) {
          return self_14->begin;
        }
        float end_7(::BareRuby::aot::Range_1* self_15) {
          return self_15->end;
        }
        int32_t end_8(::BareRuby::aot::Range_3* self_16) {
          return self_16->end;
        }
        int32_t end_9(::BareRuby::aot::Range_4* self_17) {
          return self_17->end;
        }
        void end_10(::BareRuby::aot::Range_2* self_18) {
        }
        bool exclude_end_p_11(::BareRuby::aot::Range_2* self_19) {
          return self_19->exclude_end;
        }
        int32_t first_12(::BareRuby::aot::Object* self_20, ::BareRuby::aot::Range_1* range_21) {
          return ::BareRuby::aot::begin_5(range_21);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_22{&main_object};
            ::BareRuby::aot::Range_1* a_23{};
            int32_t b_24{};
            float c_25{};
            ::BareRuby::aot::Range_2* d_26{};
            bool e_27{};
            int32_t f_28{};
            int32_t g_29{};
            ::BareRuby::aot::Range_4* h_30{};
            int32_t i_31{};
            int32_t j_32{};
            int32_t arg_38{};
            ::BareRuby::aot::Range_1 region_33{};
            ::BareRuby::aot::Range_2 region_34{};
            ::BareRuby::aot::Range_4 region_35{};
            a_23 = &(region_33 = ::BareRuby::aot::Range_1{1, 2.5f, false});
            b_24 = ::BareRuby::aot::first_12(self_22, a_23);
            c_25 = ::BareRuby::aot::end_7(a_23);
            d_26 = &(region_34 = ::BareRuby::aot::Range_2{3, true});
            e_27 = ::BareRuby::aot::exclude_end_p_11(d_26);
            ::BareRuby::aot::Range_2 region_36{};
            f_28 = ::BareRuby::aot::begin_6(&(region_36 = ::BareRuby::aot::Range_2{3, false}));
            ::BareRuby::aot::Range_3 region_37{};
            g_29 = ::BareRuby::aot::end_8(&(region_37 = ::BareRuby::aot::Range_3{4, false}));
            h_30 = ((i_31 = 5), arg_38 = i_31, &(region_35 = ::BareRuby::aot::Range_4{arg_38, 6, false}));
            j_32 = ::BareRuby::aot::end_9(h_30);
            ::BareRuby::aot::end_10(d_26);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with two ranges passed to one method" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          attr_reader :end
        end
        def second(first, second) = second.end
        a = second(1..2, 3..4)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t end_2(::BareRuby::aot::Range_1*);
        int32_t second_3(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, ::BareRuby::aot::Range_1*);
        int32_t end_2(::BareRuby::aot::Range_1* self_4) {
          return self_4->end;
        }
        int32_t second_3(::BareRuby::aot::Object* self_5, ::BareRuby::aot::Range_1* first_6, ::BareRuby::aot::Range_1* second_7) {
          return ::BareRuby::aot::end_2(second_7);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_8{&main_object};
            int32_t a_9{};
            ::BareRuby::aot::Range_1* arg_12{};
            ::BareRuby::aot::Range_1* arg_13{};
            ::BareRuby::aot::Range_1 region_10{};
            ::BareRuby::aot::Range_1 region_11{};
            a_9 = (arg_12 = &(region_10 = ::BareRuby::aot::Range_1{1, 2, false}), arg_13 = &(region_11 = ::BareRuby::aot::Range_1{3, 4, false}), ::BareRuby::aot::second_3(self_8, arg_12, arg_13));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an instance variable of a range that only an uncalled method assigns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def tag = @tag ? 1 : 2
          def store(v)
            @tag = v
          end
        end
        a = (1..2).tag
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t tag_2(::BareRuby::aot::Range_1*);
        int32_t tag_2(::BareRuby::aot::Range_1* self_3) {
          return 2;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_4{&main_object};
            int32_t a_5{};
            ::BareRuby::aot::Range_1 region_6{};
            a_5 = ::BareRuby::aot::tag_2(&(region_6 = ::BareRuby::aot::Range_1{1, 2, false}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a call that assigns an instance variable of a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def store(v) = @tag = v
        end
        (1..2.5).store(1)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: can't modify frozen Range") }
    end

    context "with a call that assigns the beginning of a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Range
          def move
            @begin = 5
          end
        end
        (1..2).move
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:7: can't modify frozen Range") }
    end

    context "with arrays of integers, instances, arrays, nil and nothing" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def length = Primitive.array_length
        end
        class Pin
          def initialize(number)
            @number = number
          end
        end
        a = [1, 2, 3]
        b = a.length
        c = [1, nil]
        d = []
        e = [nil, nil].length
        f = [[1.5], [2.5, 3.5]]
        g = [Pin.new(1), nil]
        h = [true, nil]
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Pin_1;
        struct Object {};
        struct Pin_1 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
        int32_t length_3(::BareRuby::Array<int32_t>*);
        int32_t length_4(::BareRuby::Array<bool>*);
        int32_t initialize_5(::BareRuby::aot::Pin_1*, int32_t);
        ::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_6, int32_t forwarded_7) {
          *region_6 = ::BareRuby::aot::Pin_1{};
          ::BareRuby::aot::initialize_5(region_6, forwarded_7);
          return region_6;
        }
        int32_t length_3(::BareRuby::Array<int32_t>* self_8) {
          return self_8->length;
        }
        int32_t length_4(::BareRuby::Array<bool>* self_9) {
          return self_9->length;
        }
        int32_t initialize_5(::BareRuby::aot::Pin_1* self_10, int32_t number_11) {
          return (self_10->number = ::BareRuby::Nilable<int32_t>{true, number_11}).value;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_12{&main_object};
            ::BareRuby::Array<int32_t>* a_13{};
            int32_t b_14{};
            ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* c_15{};
            ::BareRuby::Array<bool>* d_16{};
            int32_t e_17{};
            ::BareRuby::Array<::BareRuby::Array<float>*>* f_18{};
            ::BareRuby::Array<::BareRuby::aot::Pin_1*>* g_19{};
            ::BareRuby::Array<uint8_t>* h_20{};
            ::BareRuby::Array<float>* arg_31{};
            ::BareRuby::Array<float>* arg_32{};
            ::BareRuby::ArrayRegion<int32_t, 3> region_21{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_22{};
            ::BareRuby::ArrayRegion<bool, 0> region_23{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<float>*, 2> region_24{};
            ::BareRuby::ArrayRegion<float, 1> region_25{};
            ::BareRuby::ArrayRegion<float, 2> region_26{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Pin_1*, 2> region_27{};
            ::BareRuby::aot::Pin_1 region_28{};
            ::BareRuby::ArrayRegion<uint8_t, 2> region_29{};
            a_13 = region_21.assign({1, 2, 3});
            b_14 = ::BareRuby::aot::length_3(a_13);
            c_15 = region_22.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{}});
            d_16 = region_23.assign({});
            ::BareRuby::ArrayRegion<bool, 2> region_30{};
            e_17 = ::BareRuby::aot::length_4(region_30.assign({false, false}));
            f_18 = (arg_31 = region_25.assign({1.5f}), arg_32 = region_26.assign({2.5f, 3.5f}), region_24.assign({arg_31, arg_32}));
            g_19 = region_27.assign({::BareRuby::aot::new_2(&region_28, 1), nullptr});
            h_20 = region_29.assign({static_cast<uint8_t>(true), 2});
          }
        }
      CPP

      let(:array_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstdint>
        namespace BareRuby {
        template <typename T>
        struct Array {
          T* elements;
          int32_t length;
          template <typename Index>
          T* at(Index index) const {
            const auto position = index < 0 ? index + length : index;
            return position >= 0 && position < length ? elements + position : nullptr;
          }
        };
        template <typename T, int32_t Capacity>
        struct ArrayRegion {
          std::array<T, Capacity> elements;
          Array<T> array;
          Array<T>* assign(const std::array<T, Capacity>& values) {
            elements = values;
            array = {elements.data(), Capacity};
            return &array;
          }
        };
        }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp", "array.hpp") }
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("array.hpp")).to eq(array_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a native method of a class whose instance variables hold arrays and a range" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Led
          def initialize(pin)
            @pin = pin
          end
        end
        class Strip
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Strip }
          def initialize(leds, tags, rows, span)
            @leds = leds
            @tags = tags
            @rows = rows
            @span = span
          end
        end
        module Kit
          class Tag
            Primitive.native_def :read, function: :read, returns: Int, parameters: { self: Tag }
            def initialize(id)
              @id = id
            end
          end
        end
        Strip.new([Led.new(5), nil], [Kit::Tag.new(8)], [[1, 2], [3, 4]], 1..9).show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Led_1;
        struct Range_2;
        struct Kit {
          struct Tag;
        };
        struct Strip {
          ::BareRuby::Array<::BareRuby::aot::Led_1*>* leds{};
          ::BareRuby::Array<::BareRuby::aot::Kit::Tag*>* tags{};
          ::BareRuby::Array<::BareRuby::Array<int32_t>*>* rows{};
          ::BareRuby::aot::Range_2* span{};
        };
        struct Kit::Tag {
          ::BareRuby::Nilable<int32_t> id{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Strip::show(BareRuby::aot::Strip* self) {
          std::printf("%d %d %d\\n", self->leds->length, self->tags->elements[0]->id.value, self->rows->elements[1]->elements[0]);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2 8 3\n") }
    end

    context "with an array and a range that a method two calls away keeps in the instance the program creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Array
          def length = Primitive.array_length
        end
        class Range
          attr_reader :end
        end
        class Strip
          def initialize = store
          def store
            @levels = [1, 2]
            @limits = 0..9
            nil
          end
          def size = @levels.length
          def last = @limits.end
        end
        strip = Strip.new
        a = strip.size
        b = strip.last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Strip_1;
        struct Range_2;
        struct Object {};
        struct Strip_1 {
          ::BareRuby::Array<int32_t>* levels{};
          ::BareRuby::aot::Range_2* limits{};
        };
        struct Range_2 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        int32_t length_4(::BareRuby::Array<int32_t>*);
        int32_t end_5(::BareRuby::aot::Range_2*);
        void initialize_6(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        void store_7(::BareRuby::aot::Strip_1*, ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*);
        int32_t size_8(::BareRuby::aot::Strip_1*);
        int32_t last_9(::BareRuby::aot::Strip_1*);
        ::BareRuby::aot::Strip_1* new_3(::BareRuby::aot::Strip_1* region_10, ::BareRuby::ArrayRegion<int32_t, 2>* region_11, ::BareRuby::aot::Range_2* region_12) {
          *region_10 = ::BareRuby::aot::Strip_1{};
          ::BareRuby::aot::initialize_6(region_10, region_11, region_12);
          return region_10;
        }
        int32_t length_4(::BareRuby::Array<int32_t>* self_13) {
          return self_13->length;
        }
        int32_t end_5(::BareRuby::aot::Range_2* self_14) {
          return self_14->end;
        }
        void initialize_6(::BareRuby::aot::Strip_1* self_15, ::BareRuby::ArrayRegion<int32_t, 2>* region_16, ::BareRuby::aot::Range_2* region_17) {
          ::BareRuby::aot::store_7(self_15, region_16, region_17);
        }
        void store_7(::BareRuby::aot::Strip_1* self_18, ::BareRuby::ArrayRegion<int32_t, 2>* region_19, ::BareRuby::aot::Range_2* region_20) {
          self_18->levels = region_19->assign({1, 2});
          self_18->limits = &(*region_20 = ::BareRuby::aot::Range_2{0, 9, false});
        }
        int32_t size_8(::BareRuby::aot::Strip_1* self_21) {
          ::BareRuby::Array<int32_t>* arg_22{};
          return (arg_22 = self_21->levels, (arg_22 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::length_4(arg_22));
        }
        int32_t last_9(::BareRuby::aot::Strip_1* self_23) {
          ::BareRuby::aot::Range_2* arg_24{};
          return (arg_24 = self_23->limits, (arg_24 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::end_5(arg_24));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_25{&main_object};
            ::BareRuby::aot::Strip_1* strip_26{};
            int32_t a_27{};
            int32_t b_28{};
            ::BareRuby::aot::Strip_1 region_29{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_30{};
            ::BareRuby::aot::Range_2 region_31{};
            strip_26 = ::BareRuby::aot::new_3(&region_29, &region_30, &region_31);
            a_27 = ::BareRuby::aot::size_8(strip_26);
            b_28 = ::BareRuby::aot::last_9(strip_26);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arrays and a range that methods create and return, once through a call of the method itself" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def length = Primitive.array_length
        end
        class Range
          attr_reader :end
        end
        def pair(n) = [n, 2]
        def span(n) = 1..n
        def last(done)
          return [7] if done
          last(true)
        end
        a = pair(3)
        b = pair(4)
        c = a.length
        d = b.length
        e = span(9).end
        f = last(false).length
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        int32_t length_2(::BareRuby::Array<int32_t>*);
        int32_t length_3(::BareRuby::Array<int32_t>*);
        int32_t end_4(::BareRuby::aot::Range_1*);
        ::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 2>*, int32_t);
        ::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object*, ::BareRuby::aot::Range_1*, int32_t);
        ::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 1>*, bool);
        int32_t length_2(::BareRuby::Array<int32_t>* self_8) {
          return self_8->length;
        }
        int32_t length_3(::BareRuby::Array<int32_t>* self_9) {
          return self_9->length;
        }
        int32_t end_4(::BareRuby::aot::Range_1* self_10) {
          return self_10->end;
        }
        ::BareRuby::Array<int32_t>* pair_5(::BareRuby::aot::Object* self_11, ::BareRuby::ArrayRegion<int32_t, 2>* region_12, int32_t n_13) {
          return region_12->assign({n_13, 2});
        }
        ::BareRuby::aot::Range_1* span_6(::BareRuby::aot::Object* self_14, ::BareRuby::aot::Range_1* region_15, int32_t n_16) {
          return &(*region_15 = ::BareRuby::aot::Range_1{1, n_16, false});
        }
        ::BareRuby::Array<int32_t>* last_7(::BareRuby::aot::Object* self_17, ::BareRuby::ArrayRegion<int32_t, 1>* region_18, bool done_19) {
          if (done_19) {
            return region_18->assign({7});
          }
          return ::BareRuby::aot::last_7(self_17, region_18, true);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_20{&main_object};
            ::BareRuby::Array<int32_t>* a_21{};
            ::BareRuby::Array<int32_t>* b_22{};
            int32_t c_23{};
            int32_t d_24{};
            int32_t e_25{};
            int32_t f_26{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_27{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_28{};
            a_21 = ::BareRuby::aot::pair_5(self_20, &region_27, 3);
            b_22 = ::BareRuby::aot::pair_5(self_20, &region_28, 4);
            c_23 = ::BareRuby::aot::length_2(a_21);
            d_24 = ::BareRuby::aot::length_2(b_22);
            ::BareRuby::aot::Range_1 region_29{};
            e_25 = ::BareRuby::aot::end_4(::BareRuby::aot::span_6(self_20, &region_29, 9));
            ::BareRuby::ArrayRegion<int32_t, 1> region_30{};
            f_26 = ::BareRuby::aot::length_3(::BareRuby::aot::last_7(self_20, &region_30, false));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of the elements of arrays" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        a = [1, 2]
        b = a[-1]
        c = [2.5, nil][0]
        d = [true][5]
        e = [[1], nil][0]
        f = [nil][0]
        g = [][0]
        h = [Object][0]
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        ::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>*, int32_t);
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
        uint8_t aref_3(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t);
        void aref_5(::BareRuby::Array<bool>*, int32_t);
        void aref_6(::BareRuby::Array<bool>*, int32_t);
        bool aref_7(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_1(::BareRuby::Array<int32_t>* self_8, int32_t index_9) {
          int32_t* element_10{};
          return (element_10 = self_8->at(index_9), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{});
        }
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_11, int32_t index_12) {
          ::BareRuby::Nilable<float>* element_13{};
          return (element_13 = self_11->at(index_12), element_13 != nullptr ? *element_13 : ::BareRuby::Nilable<float>{});
        }
        uint8_t aref_3(::BareRuby::Array<bool>* self_14, int32_t index_15) {
          bool* element_16{};
          return (element_16 = self_14->at(index_15), element_16 != nullptr ? static_cast<uint8_t>(*element_16) : 2);
        }
        ::BareRuby::Array<int32_t>* aref_4(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_17, int32_t index_18) {
          ::BareRuby::Array<int32_t>** element_19{};
          return (element_19 = self_17->at(index_18), element_19 != nullptr ? *element_19 : nullptr);
        }
        void aref_5(::BareRuby::Array<bool>* self_20, int32_t index_21) {
          static_cast<void>(self_20->at(index_21));
        }
        void aref_6(::BareRuby::Array<bool>* self_22, int32_t index_23) {
          static_cast<void>(self_22->at(index_23));
        }
        bool aref_7(::BareRuby::Array<bool>* self_24, int32_t index_25) {
          return self_24->at(index_25) != nullptr;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_26{&main_object};
            ::BareRuby::Array<int32_t>* a_27{};
            ::BareRuby::Nilable<int32_t> b_28{};
            ::BareRuby::Nilable<float> c_29{};
            uint8_t d_30{2};
            ::BareRuby::Array<int32_t>* e_31{};
            bool h_32{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_33{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_34{};
            ::BareRuby::ArrayRegion<int32_t, 1> region_35{};
            ::BareRuby::ArrayRegion<bool, 1> region_36{};
            a_27 = region_33.assign({1, 2});
            b_28 = ::BareRuby::aot::aref_1(a_27, -1);
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_37{};
            c_29 = ::BareRuby::aot::aref_2(region_37.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}}), 0);
            ::BareRuby::ArrayRegion<bool, 1> region_38{};
            d_30 = ::BareRuby::aot::aref_3(region_38.assign({true}), 5);
            e_31 = ::BareRuby::aot::aref_4(region_34.assign({region_35.assign({1}), nullptr}), 0);
            ::BareRuby::ArrayRegion<bool, 1> region_39{};
            ::BareRuby::aot::aref_5(region_39.assign({false}), 0);
            ::BareRuby::ArrayRegion<bool, 0> region_40{};
            ::BareRuby::aot::aref_6(region_40.assign({}), 0);
            h_32 = ::BareRuby::aot::aref_7(region_36.assign({false}), 0);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to the elements of arrays" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1, 2]
        a[-1] = 5
        b = (a[3_000_000_000] = 6)
        c = [2.5, nil]
        c[0] = nil
        c[1] = 3.5
        d = [nil]
        d[0] = nil
        e = [a, nil]
        e[1] = a
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t aset_1(::BareRuby::Array<int32_t>*, int64_t, int32_t);
        void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t);
        float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>*, int32_t, float);
        void aset_4(::BareRuby::Array<bool>*, int32_t);
        ::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>*, int32_t, ::BareRuby::Array<int32_t>*);
        int32_t aset_1(::BareRuby::Array<int32_t>* self_6, int64_t index_7, int32_t value_8) {
          int64_t arg_9{};
          int32_t arg_10{};
          int32_t* element_11{};
          return (arg_9 = index_7, arg_10 = value_8, element_11 = self_6->at(arg_9), (element_11 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_11 = arg_10, arg_10);
        }
        void aset_2(::BareRuby::Array<::BareRuby::Nilable<float>>* self_12, int32_t index_13) {
          int32_t arg_14{};
          ::BareRuby::Nilable<float>* element_15{};
          (arg_14 = index_13, element_15 = self_12->at(arg_14), (element_15 != nullptr ? static_cast<void>(0) : \
        std::terminate()), *element_15 = ::BareRuby::Nilable<float>{}, static_cast<void>(0));
        }
        float aset_3(::BareRuby::Array<::BareRuby::Nilable<float>>* self_16, int32_t index_17, float value_18) {
          int32_t arg_19{};
          float arg_20{};
          ::BareRuby::Nilable<float>* element_21{};
          return (arg_19 = index_17, arg_20 = value_18, element_21 = self_16->at(arg_19), (element_21 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_21 = ::BareRuby::Nilable<float>{true, arg_20}, arg_20);
        }
        void aset_4(::BareRuby::Array<bool>* self_22, int32_t index_23) {
          int32_t arg_24{};
          bool* element_25{};
          (arg_24 = index_23, element_25 = self_22->at(arg_24), (element_25 != nullptr ? static_cast<void>(0) : \
        std::terminate()), *element_25 = false, static_cast<void>(0));
        }
        ::BareRuby::Array<int32_t>* aset_5(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_26, int32_t index_27, \
        ::BareRuby::Array<int32_t>* value_28) {
          int32_t arg_29{};
          ::BareRuby::Array<int32_t>* arg_30{};
          ::BareRuby::Array<int32_t>** element_31{};
          return (arg_29 = index_27, arg_30 = value_28, element_31 = self_26->at(arg_29), (element_31 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_31 = arg_30, arg_30);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_32{&main_object};
            ::BareRuby::Array<int32_t>* a_33{};
            int32_t b_34{};
            ::BareRuby::Array<::BareRuby::Nilable<float>>* c_35{};
            ::BareRuby::Array<bool>* d_36{};
            ::BareRuby::Array<::BareRuby::Array<int32_t>*>* e_37{};
            ::BareRuby::Array<::BareRuby::Array<int32_t>*>* arg_42{};
            ::BareRuby::Array<int32_t>* arg_43{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_38{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<float>, 2> region_39{};
            ::BareRuby::ArrayRegion<bool, 1> region_40{};
            ::BareRuby::ArrayRegion<::BareRuby::Array<int32_t>*, 2> region_41{};
            a_33 = region_38.assign({1, 2});
            ::BareRuby::aot::aset_1(a_33, static_cast<int64_t>(-1), 5);
            b_34 = (::BareRuby::aot::aset_1(a_33, 3000000000, 6), 6);
            c_35 = region_39.assign({::BareRuby::Nilable<float>{true, 2.5f}, ::BareRuby::Nilable<float>{}});
            ::BareRuby::aot::aset_2(c_35, 0);
            ::BareRuby::aot::aset_3(c_35, 1, 3.5f);
            d_36 = region_40.assign({false});
            ::BareRuby::aot::aset_4(d_36, 0);
            e_37 = region_41.assign({a_33, nullptr});
            (arg_42 = e_37, arg_43 = a_33, ::BareRuby::aot::aset_5(arg_42, 1, arg_43));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a Float and a value that may be nil as the index of an array" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        a = [[1], [2]][1.5]
        b = [0.5][0]
        c = [true][b]
      RUBY

      let(:expected_functions) { <<~CPP }
        ::BareRuby::Array<int32_t>* aref_1(::BareRuby::Array<::BareRuby::Array<int32_t>*>* self_4, float index_5) {
          ::BareRuby::Array<int32_t>** element_6{};
          return (element_6 = self_4->at(static_cast<int32_t>(index_5)), element_6 != nullptr ? *element_6 : nullptr);
        }
        ::BareRuby::Nilable<float> aref_2(::BareRuby::Array<float>* self_7, int32_t index_8) {
          float* element_9{};
          return (element_9 = self_7->at(index_8), element_9 != nullptr ? ::BareRuby::Nilable<float>{true, *element_9} : ::BareRuby::Nilable<float>{});
        }
        uint8_t aref_3(::BareRuby::Array<bool>* self_10, ::BareRuby::Nilable<float> index_11) {
          ::BareRuby::Nilable<float> arg_12{};
          bool* element_13{};
          return (arg_12 = index_11, (arg_12.present ? static_cast<void>(0) : std::terminate()), (element_13 = self_10->at(static_cast<int32_t>(arg_12.value)), element_13 != nullptr ? static_cast<uint8_t>(*element_13) : 2));
        }
      CPP

      it { expect(files.fetch("main.cpp")).to include(expected_functions) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with methods whose names are operators" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          def initialize = nil
          def [](a) = 1
          def []=(a, b)
            2
          end
          def ==(a) = 3
          def ===(a) = 4
          def !=(a) = 5
          def ! = 6
          def =~(a) = 7
          def !~(a) = 8
          def <=>(a) = 9
          def <(a) = 10
          def <=(a) = 11
          def >(a) = 12
          def >=(a) = 13
          def +(a) = 14
          def -(a) = 15
          def *(a) = 16
          def /(a) = 17
          def %(a) = 18
          def **(a) = 19
          def <<(a) = 20
          def >>(a) = 21
          def &(a) = 22
          def |(a) = 23
          def ^(a) = 24
          def ~ = 25
          def +@ = 26
          def -@ = 27
        end
        a = Pin.new
        b = a[1]
        a[1] = 2
        c = a == 1
        d = a === 1
        e = a != 1
        f = !a
        g = a =~ 1
        h = a !~ 1
        i = a <=> 1
        j = a < 1
        k = a <= 1
        l = a > 1
        m = a >= 1
        n = a + 1
        o = a - 1
        p = a * 1
        q = a / 1
        r = a % 1
        s = a**1
        t = a << 1
        u = a >> 1
        v = a & 1
        w = a | 1
        x = a ^ 1
        y = ~a
        z = +a
        aa = -a
      RUBY

      let(:function_names) { files.fetch("main.cpp").scan(/^int32_t (\w+)_\d+\(.*\);$/).flatten }

      let(:expected_names) { <<~NAMES.split }
        aref aset eq eqq not_equal not match not_match cmp lt le gt ge plus minus mul div modulo pow lshift rshift
        and or xor comp uplus uminus
      NAMES

      it { expect(function_names).to eq(expected_names) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read of an array at nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1][nil]
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no implicit conversion from nil to integer") }
    end

    context "with an assignment to an element of an array at nil" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def set(value) = Primitive.array_store(nil, value)
        end
        [1].set(2)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:6: no implicit conversion from nil to integer") }
    end

    context "with a read of an array at nil that never runs" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        def pick(list)
          return 1
          list[nil]
        end
        a = pick([1])
      RUBY

      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an array of elements that a method of an array reads" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def length = Primitive.array_length
          def ends = [Primitive.array_element(0), Primitive.array_element(-1), length].length
        end
        a = [1, 2].ends
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t length_1(::BareRuby::Array<int32_t>*);
        int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*);
        int32_t ends_3(::BareRuby::Array<int32_t>*);
        int32_t length_1(::BareRuby::Array<int32_t>* self_4) {
          return self_4->length;
        }
        int32_t length_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5) {
          return self_5->length;
        }
        int32_t ends_3(::BareRuby::Array<int32_t>* self_6) {
          int32_t* element_8{};
          ::BareRuby::Nilable<int32_t> arg_9{};
          int32_t* element_10{};
          ::BareRuby::Nilable<int32_t> arg_11{};
          ::BareRuby::Nilable<int32_t> arg_12{};
          ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_7{};
          return ::BareRuby::aot::length_2((arg_9 = (element_8 = self_6->at(0), element_8 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_8} : ::BareRuby::Nilable<int32_t>{}), arg_11 = (element_10 = self_6->at(-1), element_10 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_10} : ::BareRuby::Nilable<int32_t>{}), arg_12 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::length_1(self_6)}, region_7.assign({arg_9, arg_11, arg_12})));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            int32_t a_14{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_15{};
            a_14 = ::BareRuby::aot::ends_3(region_15.assign({1, 2}));
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with array elements and range ends that return" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          attr_reader :end
        end
        def pick(n, c)
          list = [n, (c ? (return 7) : 8), n]
          list[1]
        end
        def last(n, c)
          range = n..(return 5 if c; 4)
          range.end
        end
        def never(n)
          [n, (nil || (return 6); n), n]
          0
        end
        a = pick(1, true)
        b = pick(1, false)
        c = last(1, true)
        d = last(1, false)
        e = never(1)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>*, int32_t);
        int32_t end_3(::BareRuby::aot::Range_1*);
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, int32_t, bool);
        int32_t last_5(::BareRuby::aot::Object*, int32_t, bool);
        int32_t never_6(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<int32_t>* self_7, int32_t index_8) {
          int32_t* element_9{};
          return (element_9 = self_7->at(index_8), element_9 != nullptr ? ::BareRuby::Nilable<int32_t>{true, *element_9} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t end_3(::BareRuby::aot::Range_1* self_10) {
          return self_10->end;
        }
        ::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_11, int32_t n_12, bool c_13) {
          ::BareRuby::Array<int32_t>* list_14{};
          int32_t arg_16{};
          int32_t arg_17{};
          ::BareRuby::ArrayRegion<int32_t, 3> region_15{};
          arg_16 = n_12;
          {
            if (c_13) {
              return ::BareRuby::Nilable<int32_t>{true, 7};
            } else {
              arg_17 = 8;
            }
          }
          list_14 = region_15.assign({arg_16, arg_17, n_12});
          return ::BareRuby::aot::aref_2(list_14, 1);
        }
        int32_t last_5(::BareRuby::aot::Object* self_18, int32_t n_19, bool c_20) {
          ::BareRuby::aot::Range_1* range_21{};
          int32_t arg_23{};
          ::BareRuby::aot::Range_1 region_22{};
          arg_23 = n_19;
          if (c_20) {
            return 5;
          }
          range_21 = &(region_22 = ::BareRuby::aot::Range_1{arg_23, 4, false});
          return ::BareRuby::aot::end_3(range_21);
        }
        int32_t never_6(::BareRuby::aot::Object* self_24, int32_t n_25) {
          ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 3> region_26{};
          {
            return 6;
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_27{&main_object};
            ::BareRuby::Nilable<int32_t> a_28{};
            ::BareRuby::Nilable<int32_t> b_29{};
            int32_t c_30{};
            int32_t d_31{};
            int32_t e_32{};
            a_28 = ::BareRuby::aot::pick_4(self_27, 1, true);
            b_29 = ::BareRuby::aot::pick_4(self_27, 1, false);
            c_30 = ::BareRuby::aot::last_5(self_27, 1, true);
            d_31 = ::BareRuby::aot::last_5(self_27, 1, false);
            e_32 = ::BareRuby::aot::never_6(self_27, 1);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an array and a range that a loop creates again from the ones before them" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          attr_reader :begin, :end
        end
        list = [1, 2]
        range = 1..2
        i = true
        while i
          list = [list[1], list[0]]
          range = range.end..range.begin
          i = false
        end
        a = list[0]
        b = range.begin
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>*, int32_t);
        int32_t begin_3(::BareRuby::aot::Range_1*);
        int32_t end_4(::BareRuby::aot::Range_1*);
        ::BareRuby::Nilable<int32_t> aref_2(::BareRuby::Array<::BareRuby::Nilable<int32_t>>* self_5, int32_t index_6) {
          ::BareRuby::Nilable<int32_t>* element_7{};
          return (element_7 = self_5->at(index_6), element_7 != nullptr ? *element_7 : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t begin_3(::BareRuby::aot::Range_1* self_8) {
          return self_8->begin;
        }
        int32_t end_4(::BareRuby::aot::Range_1* self_9) {
          return self_9->end;
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_10{&main_object};
            ::BareRuby::Array<::BareRuby::Nilable<int32_t>>* list_11{};
            ::BareRuby::aot::Range_1* range_12{};
            bool i_13{};
            ::BareRuby::Nilable<int32_t> a_14{};
            int32_t b_15{};
            ::BareRuby::Nilable<int32_t> arg_20{};
            ::BareRuby::Nilable<int32_t> arg_21{};
            int32_t arg_22{};
            int32_t arg_23{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_16{};
            ::BareRuby::aot::Range_1 region_17{};
            ::BareRuby::ArrayRegion<::BareRuby::Nilable<int32_t>, 2> region_18{};
            ::BareRuby::aot::Range_1 region_19{};
            list_11 = region_16.assign({::BareRuby::Nilable<int32_t>{true, 1}, ::BareRuby::Nilable<int32_t>{true, 2}});
            range_12 = &(region_17 = ::BareRuby::aot::Range_1{1, 2, false});
            i_13 = true;
            while (i_13) {
              list_11 = (arg_20 = ::BareRuby::aot::aref_2(list_11, 1), arg_21 = ::BareRuby::aot::aref_2(list_11, 0), region_18.assign({arg_20, arg_21}));
              range_12 = (arg_22 = ::BareRuby::aot::end_4(range_12), arg_23 = ::BareRuby::aot::begin_3(range_12), &(region_19 = ::BareRuby::aot::Range_1{arg_22, arg_23, false}));
              i_13 = false;
            }
            a_14 = ::BareRuby::aot::aref_2(list_11, 0);
            b_15 = ::BareRuby::aot::begin_3(range_12);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with indexes of an array and a beginning of a range that never have a value" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def first = Primitive.array_element((nil || (return 1); 0))
          def fill = Primitive.array_store((nil || (return 2); 0), 3)
        end
        class Object
          def ends(n)
            (nil || (return n); n)..n
            0
          end
        end
        a = [5].first
        b = [5].fill
        c = ends(6)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"

        namespace BareRuby::aot {
        struct Range_1;
        struct Object {};
        struct Range_1 {
          int32_t end{};
          bool exclude_end{};
        };
        ::BareRuby::Nilable<int32_t> first_2(::BareRuby::Array<int32_t>*);
        int32_t fill_3(::BareRuby::Array<int32_t>*);
        int32_t ends_4(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::Nilable<int32_t> first_2(::BareRuby::Array<int32_t>* self_5) {
          {
            return ::BareRuby::Nilable<int32_t>{true, 1};
          }
        }
        int32_t fill_3(::BareRuby::Array<int32_t>* self_6) {
          {
            return 2;
          }
        }
        int32_t ends_4(::BareRuby::aot::Object* self_7, int32_t n_8) {
          ::BareRuby::aot::Range_1 region_9{};
          return n_8;
        }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to include(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with a read of the size of a pointer" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        def pointer_size = Primitive.pointer_size
        a = pointer_size
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {};
        int32_t pointer_size_1(::BareRuby::aot::Object*);
        int32_t pointer_size_1(::BareRuby::aot::Object* self_2) {
          return static_cast<int32_t>(sizeof(void*));
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_3{&main_object};
            int32_t a_4{};
            a_4 = ::BareRuby::aot::pointer_size_1(self_3);
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

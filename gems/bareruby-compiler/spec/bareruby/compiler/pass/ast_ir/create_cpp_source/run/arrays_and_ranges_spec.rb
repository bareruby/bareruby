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
    let(:fixtures) { File.expand_path("#{fixtures_path}/arrays_and_ranges", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_source) { File.read(File.join(fixtures, "#{fixture}.cpp")) }
    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:typed_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:inlined_ast) { BareRuby::Compiler::Pass::BRAST::InlineBlocks.new(typed_ast).run.result }
    let(:converted_ast) { BareRuby::Compiler::Pass::BRAST::ConvertSymbolsToIDs.new(inlined_ast).run.result }
    let(:traced_ast) { BareRuby::Compiler::Pass::BRAST::TraceReachableCode.new(converted_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::PlaceObjects.new(traced_ast).run.result }
    let(:files) { described_class.new(bareruby_ast).run.result }

    context "with ranges with both ends, without an end, with nil as an end and without a beginning" do
      let(:fixture) { "ranges_with_both_ends_and_with_one_end" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with two ranges passed to one method" do
      let(:fixture) { "two_ranges_passed_to_one_method" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an instance variable of a range that only an uncalled method assigns" do
      let(:fixture) { "instance_variable_of_range_that_only_uncalled_method_assigns" }

      it { is_expected.to eq(expected_source) }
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
      let(:fixture) { "arrays_of_integers_instances_arrays_nil_and_nothing" }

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
      it { is_expected.to eq(expected_source) }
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
      let(:fixture) { "array_and_range_kept_by_method_two_calls_away" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with arrays and a range that methods create and return, once through a call of the method itself" do
      let(:fixture) { "arrays_and_range_that_methods_create_and_return" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with reads of the elements of arrays" do
      let(:fixture) { "reads_of_elements_of_arrays" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with assignments to the elements of arrays" do
      let(:fixture) { "assignments_to_elements_of_arrays" }

      it { is_expected.to eq(expected_source) }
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
      let(:fixture) { "array_of_elements_that_method_of_array_reads" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with array elements and range ends that return" do
      let(:fixture) { "array_elements_and_range_ends_that_return" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with an array and a range that a loop creates again from the ones before them" do
      let(:fixture) { "array_and_range_that_loop_creates_again" }

      it { is_expected.to eq(expected_source) }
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
      let(:fixture) { "read_of_size_of_pointer" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end
  end
end

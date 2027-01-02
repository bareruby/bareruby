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
    let(:fixtures) { File.expand_path("#{fixtures_path}/native_methods", __dir__) }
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

    context "with native methods that take and return integers, Floats and Bools" do
      let(:fixture) { "native_methods_of_integers_floats_and_bools" }

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Integer {
        int32_t plus_ovl_int(int32_t, int32_t);
        float plus_ovl_float(int32_t, float);
        ::BareRuby::Nilable<int32_t> cmp_ovl_float(int32_t, float);
        }
        namespace BareRuby::Object {
        void show(int32_t, bool);
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Integer::plus_ovl_int(int32_t self, int32_t other) { return self + other; }
        float BareRuby::Integer::plus_ovl_float(int32_t self, float other) { return self + other; }
        BareRuby::Nilable<int32_t> BareRuby::Integer::cmp_ovl_float(int32_t self, float other) {
          return {true, self < other ? -1 : self > other};
        }
        void BareRuby::Object::show(int32_t value, bool line) { std::printf(line ? "%d\\n" : "%d", value); }
      CPP

      it { expect(files.keys).to contain_exactly("main.cpp", "nilable.hpp", "exception.hpp", "main.native.hpp") }
      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n") }
    end

    context "with native methods that take integers wider than the receiver and the arguments" do
      let(:fixture) { "native_methods_that_take_wider_integers" }

      it { is_expected.to eq(expected_source) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods that no call reaches, that a method replaces and that name a namespace" do
      let(:fixture) { "native_methods_that_no_call_reaches_and_with_namespace" }

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Board::Led {
        void on(int32_t);
        }
        namespace BareRuby::Board {
        void off();
        }
        namespace BareRuby::Pwm {
        uint8_t dim(uint8_t);
        }
        namespace BareRuby::Object {
        void tick();
        }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods in files of the same name and in the file of the program" do
      let(:pin_source) { <<~RUBY }
        class Integer
          Primitive.native_def :high, function: :high, returns: nil, parameters: { self: Int }
        end
      RUBY
      let(:pwm_source) { <<~RUBY }
        class Integer
          Primitive.native_def :duty, function: :duty, returns: nil, parameters: { self: Int, level: Int }
        end
      RUBY
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :wait, function: :wait, returns: nil, parameters: { self: Int }
        end
        1.high
        2.duty(50)
        3.wait
      RUBY

      before do
        { "pin/led.rb" => pin_source, "pwm/led.rb" => pwm_source }.each do |path, text|
          Dir.mkdir(File.dirname(path))
          File.write(path, text)
          program = BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context(path)).run.result.root.programs.after.detach
          created_ast.root.programs.insert_before(program)
        end
      end

      let(:expected_includes) { "#include \"main.native.hpp\"\n#include \"led.native.hpp\"\n" }
      let(:led_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::Integer {
        void high(int32_t);
        void duty(int32_t, int32_t);
        }
      CPP

      let(:expected_names) { %w[main.cpp nilable.hpp exception.hpp main.native.hpp led.native.hpp] }

      it { expect(files.keys).to match_array(expected_names) }
      it { expect(files.fetch("main.cpp")).to include(expected_includes) }
      it { expect(files.fetch("led.native.hpp")).to eq(led_header) }
      it { expect(gxx_errors(files)).to be_empty }
    end

    context "with native methods whose argument is an integer or nil" do
      let(:fixture) { "native_methods_whose_argument_is_integer_or_nil" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(bool value) { std::puts(value ? "true" : "false"); }
        void BareRuby::Object::show_int(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Object::show_nil() { std::puts("nil"); }
        bool BareRuby::Integer::eq_int(int32_t self, int32_t other) { return self == other; }
        bool BareRuby::Integer::eq_nil(int32_t) { return false; }
        int32_t BareRuby::Integer::cmp_int(int32_t self, int32_t other) { return (self > other) - (self < other); }
        void BareRuby::Integer::cmp_nil(int32_t) {}
        int32_t BareRuby::Integer::plus_int(int32_t self, int32_t other) { return self + other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("true\nfalse\n0\nnil\n6\n") }
    end

    context "with native methods of which two arguments may be nil" do
      let(:fixture) { "native_methods_of_which_two_arguments_may_be_nil" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Object::int_int(int32_t a, bool b) { return a * 10 + b; }
        int32_t BareRuby::Object::nil_int(bool b) { return 20 + b; }
        int32_t BareRuby::Object::nil_nil() { return 30; }
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n20\n30\n") }
    end

    context "with native methods whose receiver and argument may both be nil and an attribute that takes nil" do
      let(:fixture) { "native_methods_whose_receiver_and_argument_may_be_nil" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::level(int32_t value) { std::printf("level %d\\n", value); }
        bool BareRuby::Object::level_nil() { return std::puts("level nil") >= 0; }
        void BareRuby::Object::show(bool value) { std::puts(value ? "true" : "false"); }
        bool BareRuby::NilClass::eq_int(int32_t) { return false; }
        bool BareRuby::Integer::eq_int(int32_t self, int32_t other) { return self == other; }
        bool BareRuby::Integer::eq_nil(int32_t) { return false; }
      CPP

      let(:expected_output) { "true\nfalse\nfalse\nlevel nil\nlevel 3\n" }

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with native methods that take instances of classes in a module" do
      let(:fixture) { "native_methods_that_take_instances_of_classes_in_module" }

      let(:expected_header) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "objects.hpp"

        namespace BareRuby::Object {
        void show(int32_t);
        }
        namespace BareRuby::Board::Pin {
        void raise_level(::BareRuby::aot::Board::Pin*, int32_t);
        int32_t sum(::BareRuby::aot::Board::Pin*, ::BareRuby::aot::Board::Pin*);
        int32_t sum_nil(::BareRuby::aot::Board::Pin*);
        ::BareRuby::aot::Board::Pin* peer(::BareRuby::aot::Board::Pin*);
        }
      CPP

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Bus_1;
        struct Board {
          struct Pin;
        };
        struct Board::Pin {
          ::BareRuby::Nilable<int32_t> level{};
          ::BareRuby::aot::Bus_1* bus{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        using Pin = BareRuby::aot::Board::Pin;
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        void BareRuby::Board::Pin::raise_level(::Pin* self, int32_t by) { self->level.value += by; }
        int32_t BareRuby::Board::Pin::sum(::Pin* self, ::Pin* other) { return self->level.value + other->level.value; }
        int32_t BareRuby::Board::Pin::sum_nil(::Pin* self) { return -self->level.value; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("main.native.hpp")).to eq(expected_header) }
      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("7\n12\n14\n-7\n") }
    end

    context "with native methods that take the top level and instances that point to each other" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Object }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Wire
          Primitive.native_def :join, function: :join, returns: nil, parameters: { self: Wire, node: Node }
          def initialize(node)
            @node = node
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
        class Node
          def initialize(tag, owner)
            @tag = tag
            @owner = owner
          end

          def tag=(tag)
            @tag = tag
          end
        end
        @tag = Kit::Tag.new(8)
        node = Node.new(@tag, self)
        Wire.new(node).join(node)
        show
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Node;
        struct Object;
        struct Kit {
          struct Tag;
        };
        struct Object {
          ::BareRuby::aot::Kit::Tag* tag{};
        };
        struct Wire : ::BareRuby::aot::Object {
          ::BareRuby::aot::Node* node{};
        };
        struct Node : ::BareRuby::aot::Object {
          ::BareRuby::aot::Kit::Tag* tag{};
          ::BareRuby::aot::Object* owner{};
        };
        struct Kit::Tag : ::BareRuby::aot::Object {
          ::BareRuby::Nilable<int32_t> id{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::aot::Object* self) { std::printf("%d\\n", self->tag->id.value); }
        void BareRuby::Wire::join(BareRuby::aot::Wire* self, BareRuby::aot::Node* node) {
          std::puts(self->node == node ? "joined" : "apart");
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("joined\n8\n") }
    end

    context "with native methods of a class called on instances of its subclasses" do
      let(:fixture) { "native_methods_called_on_instances_of_subclasses" }

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Board {
          struct Pin;
        };
        struct Board::Pin {
          ::BareRuby::Nilable<int32_t> name{};
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Led : ::BareRuby::aot::Board::Pin {
          ::BareRuby::Nilable<int32_t> level{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Board::Pin::sum(BareRuby::aot::Board::Pin* self, BareRuby::aot::Board::Pin* other) {
          return self->number.value + self->name.value + other->number.value;
        }
        int32_t BareRuby::Led::level(BareRuby::aot::Led* self) { return self->level.value + self->number.value; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1045\n605\n") }
    end

    context "with instance variables of one name in the top level and in a subclass of a class with native methods" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { self: Object, value: Int }
          def mark(value) = @mark = value
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          def initialize(count)
            @count = count
          end
          def count = @count
        end
        @count = 2.5
        pin = Pin.new(3)
        mark(4)
        pin.mark(5)
        pin.show(6)
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"

        namespace BareRuby::aot {
        struct Object {
          ::BareRuby::Nilable<int32_t> mark{};
          ::BareRuby::Nilable<float> count{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::aot::Object* self, int32_t value) {
          std::printf("%d\\n", self->mark.value + value);
        }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("11\n") }
    end

    context "with an instance variable of different types in the instances of a class with native methods" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Pin
          Primitive.native_def :low?, function: :low, returns: Bool, parameters: { self: Pin }
          def initialize(level)
            @level = level
          end
        end
        class Led < Pin
        end
        Pin.new(3)
        Led.new(2.5)
      RUBY

      it { expect { files }.to raise_error(BareRuby::Compiler::Error, "main.rb:11: @level has the types Int32?, Float?") }
    end
  end
end

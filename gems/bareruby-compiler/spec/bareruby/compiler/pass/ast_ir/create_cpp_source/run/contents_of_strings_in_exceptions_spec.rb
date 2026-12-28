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

    let(:core_text) { <<~'RUBY' }
      class BasicObject
        def initialize = nil
      end
      class Object < BasicObject
        Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
      end
      class Class
        def new(...) = Primitive.new_instance(...)
      end
      class String
      end
      class Integer
        Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
        Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
      end
      class Exception
      end
      class StandardError < Exception
      end
      class TypeError < StandardError
      end
      class Label
        attr_accessor :text
      end
      class LabelError < StandardError
        attr_reader :label
        def initialize(label) = @label = label
      end
      class ReadError < StandardError
        attr_reader :text
        def initialize(text) = @text = text
      end
      def name(n) = "m#{n}"
      def fail(n) = Primitive.raise_exception(ReadError, "read #{n} failed")
      def fail_with(label)
        begin
          fail(9)
        rescue ReadError => e
          show(e.text)
          show(label.text)
        end
        Primitive.raise_exception(LabelError.new(label))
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
      bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
    CPP

    context "with a method that raises a string and a method that shows one" do
      let(:program_text) { <<~RUBY }
        def show_name(n) = show(name(n))
        def raise_name(n) = Primitive.raise_exception(ReadError, name(n))
        begin
          show_name(4)
          raise_name(5)
        rescue ReadError => e
          show(e.text)
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_20{"m", 1};
        }

        namespace BareRuby::aot {
        struct ReadError_1;
        struct TypeError_2;
        struct Object {};
        struct ReadError_1 : ::BareRuby::moving::Movable {
          ::BareRuby::String* text{};
        };
        struct TypeError_2 {};
        void visit_references(ReadError_1& object) {
          ::BareRuby::moving::visit(object.text);
        }
        void visit_raised_10() {
          try {
            throw;
          } catch (::BareRuby::aot::ReadError_1* exception) {
            ::BareRuby::moving::visit_exception(exception);
          } catch (...) {}
        }
        [[noreturn]] void fail_TypeError_3();
        void initialize_4(::BareRuby::aot::TypeError_2*);
        ::BareRuby::String* text_5(::BareRuby::aot::ReadError_1*);
        ::BareRuby::String* initialize_6(::BareRuby::aot::ReadError_1*, ::BareRuby::String*);
        ::BareRuby::String* name_7(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
        void show_name_8(::BareRuby::aot::Object*, int32_t);
        [[noreturn]] void raise_name_9(::BareRuby::aot::Object*, int32_t);
        [[noreturn]] void fail_TypeError_3() {
          ::BareRuby::aot::TypeError_2* region_11 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_4(region_11);
          throw region_11;
        }
        void initialize_4(::BareRuby::aot::TypeError_2* self_12) {
        }
        ::BareRuby::String* text_5(::BareRuby::aot::ReadError_1* self_13) {
          return self_13->text;
        }
        ::BareRuby::String* initialize_6(::BareRuby::aot::ReadError_1* self_14, ::BareRuby::String* text_15) {
          return ((::BareRuby::moving::hold(self_14), self_14->text = text_15));
        }
        ::BareRuby::String* name_7(::BareRuby::aot::Object* self_16, ::BareRuby::String* region_17, int32_t n_18) {
          ::BareRuby::moving::Room contents_24{};
          ::BareRuby::String* value_19{};
          int32_t value_21{};
          ::BareRuby::String* text_22{};
          std::array<const ::BareRuby::String*, 2> parts_23{};
          ::BareRuby::moving::Frame frame_25{{}, {}};
          value_21 = n_18;
          text_22 = ::BareRuby::Integer::digit(value_21);
          parts_23 = {&::BareRuby::aot::string_20, text_22};
          if (contents_24.small(::BareRuby::joined_length(parts_23))) contents_24.start = \
        __builtin_alloca(contents_24.grow());
          *region_17 = ::BareRuby::join(parts_23, contents_24.start);
          value_19 = region_17;
          ::BareRuby::moving::leave({contents_24}, value_19, region_17);
          return value_19;
        }
        void show_name_8(::BareRuby::aot::Object* self_26, int32_t n_27) {
          ::BareRuby::moving::Room contents_31{};
          ::BareRuby::String* arg_29{};
          ::BareRuby::String* received_30{};
          ::BareRuby::String region_28{};
          received_30 = ::BareRuby::aot::name_7(self_26, &region_28, n_27);
          if (contents_31.small()) contents_31.start = __builtin_alloca(contents_31.grow());
          ::BareRuby::moving::receive(contents_31, received_30);
          arg_29 = received_30;
          ::BareRuby::Object::show(arg_29);
        }
        [[noreturn]] void raise_name_9(::BareRuby::aot::Object* self_32, int32_t n_33) {
          ::BareRuby::moving::Room contents_38{};
          ::BareRuby::String* arg_36{};
          ::BareRuby::String* received_37{};
          const std::size_t top_39 = ::BareRuby::exception_top;
          ::BareRuby::aot::ReadError_1* region_34 = ::BareRuby::allocate_exception<::BareRuby::aot::ReadError_1>();
          ::BareRuby::String* region_35 = ::BareRuby::allocate_exception<::BareRuby::String>();
          received_37 = ::BareRuby::aot::name_7(self_32, region_35, n_33);
          if (contents_38.small(::BareRuby::moving::received_size(top_39, false))) contents_38.start = \
        __builtin_alloca(contents_38.grow());
          ::BareRuby::moving::receive_all(contents_38, top_39, false, received_37);
          arg_36 = received_37;
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_6(region_34, arg_36);
          throw region_34;
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::ReadError_1>(); }
        void detach_holders() { detach<::BareRuby::aot::ReadError_1>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::aot::Object* self_40{&main_object};
              ::BareRuby::String* arg_43{};
              {
                const std::size_t top_44 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::aot::show_name_8(self_40, 4);
                  ::BareRuby::aot::raise_name_9(self_40, 5);
                } catch (::BareRuby::aot::ReadError_1* e_41) {
                  ::BareRuby::Handling handling_42{e_41};
                  (arg_43 = ::BareRuby::aot::text_5(e_41), \
        (arg_43 != nullptr ? static_cast<void>(::BareRuby::Object::show(arg_43)) : \
        ::BareRuby::aot::fail_TypeError_3()));
                  ::BareRuby::exception_top = top_44;
                }
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { is_expected.to eq("m4\nm5\n") }
    end

    context "with a method that stores a string after it created an exception" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          error = ReadError.new("x")
          label.text = name(n)
          Primitive.raise_exception(error) if n < 0
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a loop that stores a string after it created an exception" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          i = 3
          while i < n
            i = i + 1
            error = ReadError.new("x")
            label.text = name(i)
            Primitive.raise_exception(error) if n < 0
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a rescue clause that stores a string" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          begin
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            label.text = name(n)
          end
          nil
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a method that raises after it stored a string" do
      let(:program_text) { <<~RUBY }
        def store_and_raise(label, n)
          label.text = name(n)
          Primitive.raise_exception(ReadError, "x")
        end
        def store(label, n)
          begin
            store_and_raise(label, n)
          rescue ReadError
            show("rescued")
          end
          nil
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("rescued\nread 9 failed\nm5\nm5\n") }
    end

    context "with an ensure clause that stores a string and returns" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          begin
            Primitive.raise_exception(ReadError, "x")
          ensure
            label.text = name(n)
            return nil
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a block that stores a string in a begin whose exception a method rescues" do
      let(:program_text) { <<~RUBY }
        def try(label)
          begin
            yield(label)
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            show("rescued")
          end
          nil
        end
        def store(label, n)
          try(label) { |given| given.text = name(n) }
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("rescued\nread 9 failed\nm5\nm5\n") }
    end

    context "with a rescue clause that stores a string and runs its begin again" do
      let(:program_text) { <<~RUBY }
        def try(label, n)
          begin
            n = n + 1
            Primitive.raise_exception(ReadError, "x") if n < 2
            fail(n) if n < 4
          rescue ReadError => e
            show(e.text)
            show(label.text || "none")
            label.text = name(n)
            retry
          end
          Primitive.raise_exception(LabelError.new(label))
        end
        def start = try(Label.new, 0)
        begin
          start
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("x\nnone\nread 2 failed\nm1\nread 3 failed\nm2\nm3\n") }
    end

    context "with a rescue clause that returns the string that an exception keeps" do
      let(:program_text) { <<~RUBY }
        def read(n)
          begin
            Primitive.raise_exception(ReadError, "x")
          rescue ReadError
            return name(n)
          end
        end
        def read_and_fail(n)
          text = read(n)
          begin
            fail(9)
          rescue ReadError => e
            show(e.text)
            show(text)
          end
          text
        end
        def start = Primitive.raise_exception(ReadError.new(read_and_fail(5)))
        begin
          start
        rescue ReadError => e
          show(e.text)
        end
      RUBY

      it { is_expected.to eq("read 9 failed\nm5\nm5\n") }
    end

    context "with a loop that stores more strings than the memory of exceptions has room for" do
      let(:program_text) { <<~RUBY }
        def store(label, n)
          show(label.text || "none")
          i = 0
          while i < 90
            i = i + 1
            label.text = name(n)
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("none\nread 9 failed\nm5\nm5\n") }
    end

    context "with a loop that calls a method that stores a string more often than the memory of exceptions allows" do
      let(:program_text) { <<~RUBY }
        def store_once(label, n) = label.text = name(n)
        def store(label, n)
          show(label.text || "none")
          i = 0
          while i < 90
            i = i + 1
            store_once(label, n)
          end
        end
        def start(n)
          label = Label.new
          store(label, n)
          fail_with(label)
        end
        begin
          start(5)
        rescue LabelError => e
          show(e.label.text)
        end
      RUBY

      it { is_expected.to eq("none\nread 9 failed\nm5\nm5\n") }
    end
  end
end

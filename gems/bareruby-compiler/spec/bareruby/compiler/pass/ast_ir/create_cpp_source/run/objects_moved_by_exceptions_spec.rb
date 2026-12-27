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
        def raise(...) = Primitive.raise_exception(...)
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
      class Exception
        attr_reader :message
        def initialize(message = nil) = @message = message
      end
      class StandardError < Exception
      end
      class RuntimeError < StandardError
      end
      class NameError < StandardError
      end
      class NoMethodError < NameError
      end
      class Node
        attr_accessor :value, :rest
        def initialize(value, rest)
          @value = value
          @rest = rest
        end
      end
      class Holder
        attr_accessor :list, :name
      end
      # The calls take the places that the earlier calls left.
      def overwrite(n)
        return nil if n == 0
        Node.new("w#{n - 1}", overwrite(n - 1))
      end
      def show_list(node)
        while node
          show(node.value)
          node = node.rest
        end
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

    context "with a method that raises after it stored a string" do
      let(:program_text) { <<~'RUBY' }
        def set(holder, n)
          holder.name = "f#{n}"
          raise("x")
        end
        holder = Holder.new
        begin
          set(holder, 3)
        rescue RuntimeError
          overwrite(9)
        end
        show(holder.name || "")
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_41{"w", 1};
        const ::BareRuby::String string_54{"f", 1};
        const ::BareRuby::String string_59{"x", 1};
        const ::BareRuby::String string_70{"", 0};
        }

        namespace BareRuby::aot {
        struct RuntimeError_1;
        struct Holder_2;
        struct Node_3;
        struct Object {};
        struct RuntimeError_1 : ::BareRuby::moving::Movable {
          ::BareRuby::String* message{};
        };
        struct Holder_2 : ::BareRuby::moving::Movable {
          ::BareRuby::String* name{};
        };
        struct Node_3 : ::BareRuby::moving::Movable {
          ::BareRuby::String* value{};
          ::BareRuby::aot::Node_3* rest{};
        };
        void visit_references(RuntimeError_1& object) {
          ::BareRuby::moving::visit(object.message);
        }
        void visit_references(Holder_2& object) {
          ::BareRuby::moving::visit(object.name);
        }
        void visit_references(Node_3& object) {
          ::BareRuby::moving::visit(object.value);
          ::BareRuby::moving::visit(object.rest);
        }
        void initialize_4(::BareRuby::aot::Holder_2*);
        [[noreturn]] void raise_5(::BareRuby::aot::Object*, ::BareRuby::String*);
        ::BareRuby::aot::Holder_2* new_6(::BareRuby::aot::Holder_2*);
        ::BareRuby::aot::Node_3* new_7(::BareRuby::aot::Node_3*, ::BareRuby::String*, ::BareRuby::aot::Node_3*);
        ::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1*, ::BareRuby::String*);
        ::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3*, ::BareRuby::String*, ::BareRuby::aot::Node_3*);
        ::BareRuby::String* name_10(::BareRuby::aot::Holder_2*);
        ::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2*, ::BareRuby::String*);
        ::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object*, int32_t);
        [[noreturn]] void set_13(::BareRuby::aot::Object*, ::BareRuby::String*, ::BareRuby::aot::Holder_2*, int32_t);
        void initialize_4(::BareRuby::aot::Holder_2* self_14) {
        }
        [[noreturn]] void raise_5(::BareRuby::aot::Object* self_15, ::BareRuby::String* forwarded_16) {
          ::BareRuby::aot::RuntimeError_1* region_17 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_17, forwarded_16);
          throw region_17;
        }
        ::BareRuby::aot::Holder_2* new_6(::BareRuby::aot::Holder_2* region_18) {
          *region_18 = ::BareRuby::aot::Holder_2{};
          ::BareRuby::aot::initialize_4(region_18);
          return region_18;
        }
        ::BareRuby::aot::Node_3* new_7(::BareRuby::aot::Node_3* region_19, ::BareRuby::String* forwarded_20, \
        ::BareRuby::aot::Node_3* forwarded_21) {
          ::BareRuby::String* arg_22{};
          ::BareRuby::aot::Node_3* arg_23{};
          arg_22 = forwarded_20;
          arg_23 = forwarded_21;
          *region_19 = ::BareRuby::aot::Node_3{};
          ::BareRuby::aot::initialize_9(region_19, arg_22, arg_23);
          return region_19;
        }
        ::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1* self_24, ::BareRuby::String* message_25) {
          return (self_24->message = message_25);
        }
        ::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3* self_26, ::BareRuby::String* value_27, \
        ::BareRuby::aot::Node_3* rest_28) {
          self_26->value = value_27;
          ::BareRuby::moving::hold(self_26);
          return ((::BareRuby::moving::hold(self_26), self_26->rest = rest_28));
        }
        ::BareRuby::String* name_10(::BareRuby::aot::Holder_2* self_29) {
          return self_29->name;
        }
        ::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2* self_30, ::BareRuby::String* forwarded_31) {
          return ((::BareRuby::moving::hold(self_30), self_30->name = forwarded_31));
        }
        ::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object* self_32, int32_t n_33) {
          ::BareRuby::moving::Room region_38{};
          ::BareRuby::moving::Room contents_39{};
          ::BareRuby::aot::Node_3* value_34{};
          ::BareRuby::aot::Node_3 region_35{};
          ::BareRuby::aot::Node_3* value_37{};
          ::BareRuby::String* arg_40{};
          int32_t value_42{};
          ::BareRuby::String* text_43{};
          std::array<const ::BareRuby::String*, 2> parts_44{};
          ::BareRuby::aot::Node_3* arg_45{};
          ::BareRuby::aot::Node_3* received_46{};
          ::BareRuby::moving::Frame frame_47{{&region_35}, {&region_38}};
          ::BareRuby::String region_36{};
          if (::BareRuby::Integer::same(n_33, 0)) {
            value_37 = nullptr;
            ::BareRuby::moving::leave({&region_35, &region_36, region_38, contents_39}, value_37);
            return value_37;
          }
          value_42 = ::BareRuby::Integer::minus(n_33, 1);
          text_43 = ::BareRuby::Integer::digit(value_42);
          parts_44 = {&::BareRuby::aot::string_41, text_43};
          if (contents_39.small(::BareRuby::joined_length(parts_44))) contents_39.start = \
        __builtin_alloca(contents_39.grow());
          region_36 = ::BareRuby::join(parts_44, contents_39.start);
          arg_40 = &region_36;
          received_46 = ::BareRuby::aot::overwrite_12(self_32, ::BareRuby::Integer::minus(n_33, 1));
          if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
          ::BareRuby::moving::receive(region_38, received_46);
          arg_45 = received_46;
          value_34 = ::BareRuby::aot::new_7(&region_35, arg_40, arg_45);
          ::BareRuby::moving::leave({&region_35, &region_36, region_38, contents_39}, value_34);
          return value_34;
        }
        [[noreturn]] void set_13(::BareRuby::aot::Object* self_48, ::BareRuby::String* region_49, \
        ::BareRuby::aot::Holder_2* holder_50, int32_t n_51) {
          ::BareRuby::moving::Room contents_58{};
          ::BareRuby::aot::Holder_2* arg_52{};
          ::BareRuby::String* arg_53{};
          int32_t value_55{};
          ::BareRuby::String* text_56{};
          std::array<const ::BareRuby::String*, 2> parts_57{};
          ::BareRuby::moving::Frame frame_60{{}, {}};
          try {
            arg_52 = holder_50;
            value_55 = n_51;
            text_56 = ::BareRuby::Integer::digit(value_55);
            parts_57 = {&::BareRuby::aot::string_54, text_56};
            if (contents_58.small(::BareRuby::joined_length(parts_57))) contents_58.start = \
        __builtin_alloca(contents_58.grow());
            *region_49 = ::BareRuby::join(parts_57, contents_58.start);
            arg_53 = region_49;
            ::BareRuby::aot::name_set_11(arg_52, arg_53);
            ::BareRuby::aot::raise_5(self_48, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_59));
          } catch (...) {
            ::BareRuby::moving::leave({contents_58}, region_49);
            throw;
          }
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Node_3>(); drop<::BareRuby::aot::Holder_2>(); }
        void detach_holders() { detach<::BareRuby::aot::Node_3>(); detach<::BareRuby::aot::Holder_2>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::moving::Room contents_65{};
              ::BareRuby::moving::Room region_68{};
              ::BareRuby::aot::Object* self_61{&main_object};
              ::BareRuby::aot::Holder_2* holder_62{};
              ::BareRuby::String* left_71{};
              ::BareRuby::aot::Holder_2 region_63{};
              ::BareRuby::String region_64{};
              holder_62 = ::BareRuby::aot::new_6(&region_63);
              {
                const std::size_t top_69 = ::BareRuby::exception_top;
                try {
                  try {
                    ::BareRuby::aot::set_13(self_61, &region_64, holder_62, 3);
                  } catch (...) {
                    if (contents_65.small()) contents_65.start = __builtin_alloca(contents_65.grow());
                    ::BareRuby::moving::receive(contents_65);
                    throw;
                  }
                  if (contents_65.small()) contents_65.start = __builtin_alloca(contents_65.grow());
                  ::BareRuby::moving::receive(contents_65);
                } catch (::BareRuby::aot::RuntimeError_1* exception_66) {
                  ::BareRuby::Handling handling_67{exception_66};
                  ::BareRuby::aot::overwrite_12(self_61, 9);
                  if (region_68.small()) region_68.start = __builtin_alloca(region_68.grow());
                  ::BareRuby::moving::receive(region_68);
                  ::BareRuby::exception_top = top_69;
                }
              }
              ::BareRuby::Object::show(((left_71 = ::BareRuby::aot::name_10(holder_62)) != nullptr ? left_71 : \
        const_cast<::BareRuby::String*>(&::BareRuby::aot::string_70)));
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP
      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { is_expected.to eq("f3\n") }
    end

    context "with a recursive method that raises after each call stored an object" do
      let(:program_text) { <<~'RUBY' }
        def fill(holder, n)
          holder.list = Node.new("#{n}", holder.list)
          return nil if n < 0
          raise("x") if n == 0
          fill(holder, n - 1)
        end
        holder = Holder.new
        begin
          fill(holder, 3)
        rescue RuntimeError
          overwrite(9)
        end
        show_list(holder.list)
      RUBY

      it { is_expected.to eq("0\n1\n2\n3\n") }
    end

    context "with an ensure clause that stores a string while an exception leaves the method" do
      let(:program_text) { <<~'RUBY' }
        def fill(holder, n)
          begin
            holder.name = "f#{n}"
            raise("x") if n == 2
            show("#{n}")
          ensure
            holder.name = "#{holder.name || ""}e"
          end
          nil
        end
        holder = Holder.new
        fill(holder, 1)
        show(holder.name || "")
        begin
          fill(holder, 2)
        rescue RuntimeError
          show("raised")
        end
        overwrite(9)
        show(holder.name || "")
      RUBY

      it { is_expected.to eq("1\nf1e\nraised\nf2e\n") }
    end

    context "with a to_s and an initialize that raise after they stored a string" do
      let(:program_text) { <<~'RUBY' }
        $kept = Holder.new
        class Tag
          def initialize(n)
            $kept.name = "i#{n}"
            raise("x") if n == 2
          end
          def to_s
            $kept.name = "t#{1}"
            raise("x")
          end
        end
        def join = "a#{Tag.new(1)}b"
        def make
          Tag.new(2)
          nil
        end
        begin
          join
          nil
        rescue RuntimeError
          overwrite(9)
        end
        show($kept.name || "")
        begin
          make
        rescue RuntimeError
          overwrite(9)
        end
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("t1\ni2\n") }
    end

    context "with a method that catches an exception and goes on to store strings" do
      let(:program_text) { <<~'RUBY' }
        def set(holder, n)
          holder.name = "a#{n}"
          raise("x")
        end
        def add(holder, n)
          begin
            set(holder, n)
          rescue RuntimeError
            overwrite(9)
          end
          show(holder.name || "")
          holder.name = "#{holder.name || ""}b#{n + 1}"
          nil
        end
        holder = Holder.new
        add(holder, 1)
        overwrite(9)
        show(holder.name || "")
      RUBY

      it { is_expected.to eq("a1\na1b2\n") }
    end

    context "with a loop that raises after it stored objects" do
      let(:program_text) { <<~'RUBY' }
        def run(holder)
          i = 0
          while true
            holder.list = Node.new("#{i}", holder.list)
            raise("x") if i == 3
            i = i + 1
          end
        end
        holder = Holder.new
        begin
          run(holder)
        rescue RuntimeError
          overwrite(9)
        end
        show_list(holder.list)
      RUBY

      it { is_expected.to eq("3\n2\n1\n0\n") }
    end

    context "with a loop whose condition raises after it stored a string" do
      let(:program_text) { <<~'RUBY' }
        def more?(holder, i)
          raise("x") if i == 4
          true
        end
        holder = Holder.new
        i = 0
        begin
          while (holder.name = "#{holder.name || ""}#{i}"; more?(holder, i))
            i = i + 1
          end
        rescue RuntimeError
          overwrite(9)
        end
        show(holder.name || "")
      RUBY

      it { is_expected.to eq("01234\n") }
    end

    context "with two loops that an exception leaves while a variable outside the begin keeps the objects" do
      let(:program_text) { <<~'RUBY' }
        node = nil
        i = 0
        begin
          while true
            j = 0
            while j < 3
              node = Node.new("b#{i}#{j}", node)
              j = j + 1
              raise("x") if i == 1 if j == 3
            end
            i = i + 1
          end
        rescue RuntimeError
          overwrite(9)
        end
        show_list(node)
      RUBY

      it { is_expected.to eq("b12\nb11\nb10\nb02\nb01\nb00\n") }
    end

    context "with a loop in a block that raises after it joined strings" do
      let(:program_text) { <<~'RUBY' }
        class Runner
          def run
            @running = true
            yield("b")
          end
        end
        Runner.new.run do |text|
          name = text
          i = 0
          begin
            while true
              name = "#{name}#{i}"
              raise("x") if i == 2
              i = i + 1
            end
          rescue RuntimeError
            overwrite(9)
          end
          show(name)
          nil
        end
      RUBY

      it { is_expected.to eq("b012\n") }
    end

    context "with an exception whose message a loop joins before a recursive method raises it" do
      let(:program_text) { <<~'RUBY' }
        def go(n)
          message = "m"
          i = 0
          while i < n
            message = "#{message}x"
            i = i + 1
          end
          raise(message)
        end
        def deep(n)
          go(3) if n == 0
          deep(n - 1) if n < 9
          nil
        end
        begin
          deep(4)
        rescue RuntimeError => e
          show(e.message || "")
        end
        begin
          go(6)
        rescue RuntimeError => e
          show(e.message || "")
        end
      RUBY

      it { is_expected.to eq("mxxx\nmxxxxxx\n") }
    end

    context "with a loop that keeps the exceptions that it creates in a list" do
      let(:program_text) { <<~'RUBY' }
        class Entry
          attr_reader :error, :older
          def initialize(error, older)
            @error = error
            @older = older
          end
        end
        class Log
          attr_accessor :last
        end
        def fill(log, n)
          i = 0
          while i < n
            error = StandardError.new("e#{i}")
            log.last = Entry.new(error, log.last)
            i = i + 1
          end
          nil
        end
        log = Log.new
        fill(log, 4)
        overwrite(9)
        entry = log.last
        while entry
          error = entry.error
          show(error.message || "") if error
          entry = entry.older
        end
      RUBY

      it { is_expected.to eq("e3\ne2\ne1\ne0\n") }
    end

    context "with loops that make more exceptions than their memory has room for" do
      let(:program_text) { <<~'RUBY' }
        i = 0
        while i < 9
          j = 0
          while j < 9
            begin
              raise("e#{i}#{j}")
            rescue RuntimeError => e
              show(e.message || "") if j == i
            end
            j = j + 1
          end
          i = i + 1
        end
      RUBY

      it { is_expected.to eq("e00\ne11\ne22\ne33\ne44\ne55\ne66\ne77\ne88\n") }
    end
  end
end

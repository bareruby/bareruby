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
        const ::BareRuby::String string_42{"w", 1};
        const ::BareRuby::String string_55{"f", 1};
        const ::BareRuby::String string_60{"x", 1};
        const ::BareRuby::String string_71{"", 0};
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
        void visit_raised_14() {
          try {
            throw;
          } catch (::BareRuby::aot::RuntimeError_1* exception) {
            ::BareRuby::moving::visit_exception(exception);
          } catch (...) {}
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
        void initialize_4(::BareRuby::aot::Holder_2* self_15) {
        }
        [[noreturn]] void raise_5(::BareRuby::aot::Object* self_16, ::BareRuby::String* forwarded_17) {
          ::BareRuby::aot::RuntimeError_1* region_18 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_8(region_18, forwarded_17);
          throw region_18;
        }
        ::BareRuby::aot::Holder_2* new_6(::BareRuby::aot::Holder_2* region_19) {
          *region_19 = ::BareRuby::aot::Holder_2{};
          ::BareRuby::aot::initialize_4(region_19);
          return region_19;
        }
        ::BareRuby::aot::Node_3* new_7(::BareRuby::aot::Node_3* region_20, ::BareRuby::String* forwarded_21, \
        ::BareRuby::aot::Node_3* forwarded_22) {
          ::BareRuby::String* arg_23{};
          ::BareRuby::aot::Node_3* arg_24{};
          arg_23 = forwarded_21;
          arg_24 = forwarded_22;
          *region_20 = ::BareRuby::aot::Node_3{};
          ::BareRuby::aot::initialize_9(region_20, arg_23, arg_24);
          return region_20;
        }
        ::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1* self_25, ::BareRuby::String* message_26) {
          return (self_25->message = message_26);
        }
        ::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3* self_27, ::BareRuby::String* value_28, \
        ::BareRuby::aot::Node_3* rest_29) {
          self_27->value = value_28;
          ::BareRuby::moving::hold(self_27);
          return ((::BareRuby::moving::hold(self_27), self_27->rest = rest_29));
        }
        ::BareRuby::String* name_10(::BareRuby::aot::Holder_2* self_30) {
          return self_30->name;
        }
        ::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2* self_31, ::BareRuby::String* forwarded_32) {
          return ((::BareRuby::moving::hold(self_31), self_31->name = forwarded_32));
        }
        ::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object* self_33, int32_t n_34) {
          ::BareRuby::moving::Room region_39{};
          ::BareRuby::moving::Room contents_40{};
          ::BareRuby::aot::Node_3* value_35{};
          ::BareRuby::aot::Node_3 region_36{};
          ::BareRuby::aot::Node_3* value_38{};
          ::BareRuby::String* arg_41{};
          int32_t value_43{};
          ::BareRuby::String* text_44{};
          std::array<const ::BareRuby::String*, 2> parts_45{};
          ::BareRuby::aot::Node_3* arg_46{};
          ::BareRuby::aot::Node_3* received_47{};
          ::BareRuby::moving::Frame frame_48{{&region_36}, {&region_39}};
          ::BareRuby::String region_37{};
          if (::BareRuby::Integer::same(n_34, 0)) {
            value_38 = nullptr;
            ::BareRuby::moving::leave({&region_36, &region_37, region_39, contents_40}, value_38);
            return value_38;
          }
          value_43 = ::BareRuby::Integer::minus(n_34, 1);
          text_44 = ::BareRuby::Integer::digit(value_43);
          parts_45 = {&::BareRuby::aot::string_42, text_44};
          if (contents_40.small(::BareRuby::joined_length(parts_45))) contents_40.start = \
        __builtin_alloca(contents_40.grow());
          region_37 = ::BareRuby::join(parts_45, contents_40.start);
          arg_41 = &region_37;
          received_47 = ::BareRuby::aot::overwrite_12(self_33, ::BareRuby::Integer::minus(n_34, 1));
          if (region_39.small()) region_39.start = __builtin_alloca(region_39.grow());
          ::BareRuby::moving::receive(region_39, received_47);
          arg_46 = received_47;
          value_35 = ::BareRuby::aot::new_7(&region_36, arg_41, arg_46);
          ::BareRuby::moving::leave({&region_36, &region_37, region_39, contents_40}, value_35);
          return value_35;
        }
        [[noreturn]] void set_13(::BareRuby::aot::Object* self_49, ::BareRuby::String* region_50, \
        ::BareRuby::aot::Holder_2* holder_51, int32_t n_52) {
          ::BareRuby::moving::Room contents_59{};
          ::BareRuby::aot::Holder_2* arg_53{};
          ::BareRuby::String* arg_54{};
          int32_t value_56{};
          ::BareRuby::String* text_57{};
          std::array<const ::BareRuby::String*, 2> parts_58{};
          ::BareRuby::moving::Frame frame_61{{}, {}};
          try {
            arg_53 = holder_51;
            value_56 = n_52;
            text_57 = ::BareRuby::Integer::digit(value_56);
            parts_58 = {&::BareRuby::aot::string_55, text_57};
            if (contents_59.small(::BareRuby::joined_length(parts_58))) contents_59.start = \
        __builtin_alloca(contents_59.grow());
            *region_50 = ::BareRuby::join(parts_58, contents_59.start);
            arg_54 = region_50;
            ::BareRuby::aot::name_set_11(arg_53, arg_54);
            ::BareRuby::aot::raise_5(self_49, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_60));
          } catch (...) {
            ::BareRuby::moving::leave({contents_59}, region_50, \
        ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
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
              ::BareRuby::moving::Room contents_66{};
              ::BareRuby::moving::Room region_69{};
              ::BareRuby::aot::Object* self_62{&main_object};
              ::BareRuby::aot::Holder_2* holder_63{};
              ::BareRuby::String* left_72{};
              ::BareRuby::aot::Holder_2 region_64{};
              ::BareRuby::String region_65{};
              holder_63 = ::BareRuby::aot::new_6(&region_64);
              {
                const std::size_t top_70 = ::BareRuby::exception_top;
                try {
                  try {
                    ::BareRuby::aot::set_13(self_62, &region_65, holder_63, 3);
                  } catch (...) {
                    if (contents_66.small()) contents_66.start = __builtin_alloca(contents_66.grow());
                    ::BareRuby::moving::receive(contents_66, \
        ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
                    throw;
                  }
                  if (contents_66.small()) contents_66.start = __builtin_alloca(contents_66.grow());
                  ::BareRuby::moving::receive(contents_66);
                } catch (::BareRuby::aot::RuntimeError_1* exception_67) {
                  ::BareRuby::Handling handling_68{exception_67};
                  ::BareRuby::aot::overwrite_12(self_62, 9);
                  if (region_69.small()) region_69.start = __builtin_alloca(region_69.grow());
                  ::BareRuby::moving::receive(region_69);
                  ::BareRuby::exception_top = top_70;
                }
              }
              ::BareRuby::Object::show(((left_72 = ::BareRuby::aot::name_10(holder_63)) != nullptr ? left_72 : \
        const_cast<::BareRuby::String*>(&::BareRuby::aot::string_71)));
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

    context "with an exception that a caller keeps in a list while a loop raises it" do
      let(:program_text) { <<~'RUBY' }
        class LogError < StandardError
          attr_accessor :code, :older
          def initialize(code, older)
            @code = code
            @older = older
          end
        end
        class Log
          attr_accessor :last
        end
        def fill(log)
          i = 0
          while true
            error = LogError.new("#{i}", log.last)
            log.last = error
            raise(error) if i == 1
            i = i + 1
          end
        end
        log = Log.new
        begin
          fill(log)
        rescue LogError => e
          e.code = "9"
        end
        entry = log.last
        while entry
          show(entry.code || "")
          entry = entry.older
        end
      RUBY

      it { is_expected.to eq("9\n0\n") }
    end

    context "with an exception and a caller that refer to one object" do
      let(:program_text) { <<~'RUBY' }
        class ItemError < StandardError
          attr_reader :item
          def initialize(item) = @item = item
        end
        def add(holder, n)
          holder.list = Node.new("#{n}", holder.list)
          add(holder, n - 1) if 1 < n
          raise(ItemError.new(holder.list))
        end
        holder = Holder.new
        begin
          add(holder, 2)
        rescue ItemError => e
          overwrite(5)
          item = e.item
          item.value = "9" if item
        end
        begin
          raise("other")
        rescue RuntimeError
          overwrite(5)
        end
        show_list(holder.list)
      RUBY

      it { is_expected.to eq("9\n2\n") }
    end

    context "with a raise whose exception stores objects when the program creates it" do
      let(:program_text) { <<~'RUBY' }
        $kept = Holder.new
        class LimitError < StandardError
          def initialize(text)
            $kept.list = Node.new("#{text}", $kept.list)
          end
        end
        def limit(text)
          raise(LimitError, text)
        end
        def twice
          i = 1
          while i < 3
            begin
              raise(LimitError, "a#{i}")
            rescue LimitError
              overwrite(9)
            end
            i = i + 1
          end
        end
        twice
        begin
          limit("b")
        rescue LimitError
          overwrite(9)
        end
        show_list($kept.list)
      RUBY

      it { is_expected.to eq("b\na2\na1\n") }
    end

    context "with a failure whose exception stores objects when the program creates it" do
      let(:program_text) { <<~'RUBY' }
        $kept = Holder.new
        class NoMethodError
          def initialize(message = nil)
            $kept.list = Node.new("#{$count}", $kept.list)
          end
        end
        $count = 0
        def missing(n) = n == 0 ? Holder.new : nil
        def fail(n)
          $count = $count + 1
          missing(n).name = "a"
          nil
        end
        i = 1
        while i < 4
          begin
            fail(i)
          rescue NoMethodError
            overwrite(9)
          end
          i = i + 1
        end
        show_list($kept.list)
      RUBY

      it { is_expected.to eq("3\n2\n1\n") }
    end

    context "with a failure inside an expression whose method stored a string before that" do
      let(:program_text) { <<~'RUBY' }
        $kept = Holder.new
        class NoMethodError
          def initialize(message = nil)
            $kept.name = "#{$kept.name || ""}f"
          end
        end
        class Size
          attr_reader :size
          def initialize(size) = @size = size
        end
        def missing(n) = n == 0 ? Size.new(7) : nil
        def total(holder, n)
          holder.name = "#{holder.name || ""}b"
          1 + missing(n).size + 2
        end
        holder = Holder.new
        holder.name = "a"
        begin
          show("#{total(holder, 1)}")
        rescue NoMethodError
          overwrite(9)
        end
        show(holder.name || "")
        show($kept.name || "")
      RUBY

      it { is_expected.to eq("ab\nf\n") }
    end

    context "with a begin that a retry runs again after it stored objects" do
      let(:program_text) { <<~'RUBY' }
        def fill(holder)
          i = 0
          begin
            holder.list = Node.new("n#{i}", holder.list)
            i = i + 1
            overwrite(3)
            raise("again") if i < 4
          rescue RuntimeError
            retry
          end
          nil
        end
        holder = Holder.new
        fill(holder)
        overwrite(9)
        show_list(holder.list)
      RUBY

      it { is_expected.to eq("n3\nn2\nn1\nn0\n") }
    end

    context "with a begin that a retry runs again while a variable keeps a string" do
      let(:program_text) { <<~'RUBY' }
        text = "a"
        i = 0
        begin
          text = "#{text}#{i}"
          i = i + 1
          raise("again") if i < 4
        rescue RuntimeError
          retry
        end
        show(text)
      RUBY

      it { is_expected.to eq("a0123\n") }
    end

    context "with a retry whose begin has a loop and whose exception keeps the string" do
      let(:program_text) { <<~'RUBY' }
        class ItemError < StandardError
          attr_reader :item
          def initialize(item) = @item = item
        end
        def join(holder)
          tries = 0
          begin
            i = 0
            while i < 2
              holder.name = "#{holder.name || ""}#{tries}"
              i = i + 1
            end
            raise(ItemError.new(holder.name)) if tries < 3
          rescue ItemError => e
            show(e.item || "")
            tries = tries + 1
            retry
          end
          nil
        end
        holder = Holder.new
        holder.name = "a"
        join(holder)
        overwrite(9)
        show(holder.name || "")
      RUBY

      it { is_expected.to eq("a00\na0011\na001122\na00112233\n") }
    end
  end
end

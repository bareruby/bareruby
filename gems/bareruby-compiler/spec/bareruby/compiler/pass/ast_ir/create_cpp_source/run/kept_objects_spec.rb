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
    let(:fixtures) { File.expand_path("#{fixtures_path}/kept_objects", __dir__) }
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

    context "with a loop that keeps one of the objects it creates" do
      let(:fixture) { "loop_that_keeps_one_of_objects_it_creates" }

      let(:moving_text) { <<~CPP }
        #pragma once
        #include <cstddef>
        #include <cstdint>
        #include <cstring>
        #include <exception>
        #include <initializer_list>
        #include <type_traits>
        #include <utility>
        #include "exception.hpp"
        namespace BareRuby::moving {
        struct Room;
        struct Region {
          const void* start;
          std::size_t size;
          template <typename T>
          Region(const T* region) : start{region}, size{sizeof(T)} {}
          Region(const Room& room);
          Region(const void* first, std::size_t length) : start{first}, size{length} {}
          bool contains(const void* object) const {
            return reinterpret_cast<std::uintptr_t>(object) - reinterpret_cast<std::uintptr_t>(start) < size;
          }
        };
        inline bool used(std::initializer_list<Region> regions, std::initializer_list<const void*> objects) {
          for (const Region& region : regions)
            for (const void* object : objects)
              if (region.contains(object)) return true;
          return false;
        }
        inline std::size_t unused(std::initializer_list<std::initializer_list<Region>> candidates,
                                  std::initializer_list<const void*> objects) {
          std::size_t choice = 0;
          for (const std::initializer_list<Region>& regions : candidates) {
            if (!used(regions, objects)) return choice;
            choice++;
          }
          std::terminate();
        }
        template <typename T>
        T* chosen(std::initializer_list<T*> regions, std::size_t choice) {
          return regions.begin()[choice];
        }
        // A program that raises nothing takes no memory for exceptions.
        inline constexpr bool raising = false;
        inline bool raised(const void* object, std::size_t top) {
          return Region{&exception_area[top], sizeof(exception_area) - top}.contains(object);
        }
        inline Region raised_after(std::size_t top) {
          return raising ? Region{&exception_area[top], exception_top - top} : Region{nullptr, 0};
        }
        struct Record;
        struct Movable {
          Record* record{};
          // A new object in the place of a listed one stays in the list.
          Movable& operator=(const Movable&) { return *this; }
        };
        inline void forget(Movable* object) { object->record = nullptr; }
        enum class Step { visit, copy, finish };
        struct Record {
          Record* next;
          void* object;
          void* place;
          std::size_t size;
          void (*run)(Record& record, Step step);
          void (*hold)(void* object);
        };
        struct Moving {
          std::initializer_list<Region> regions{};
          bool collecting{};
          bool staying{};
          Record* first{};
          Record* last{};
          std::size_t start{};
        };
        inline Moving current{};
        // The machine gives the memory that nothing uses between the static data and the stack.
        unsigned char* unused_start();
        unsigned char* unused_end();
        inline std::size_t reverse_top = 0;
        // The top for a function that puts no string in the area of the exceptions.
        inline constexpr std::size_t no_top = sizeof(exception_area);
        std::size_t received_size(std::size_t top, bool raising);
        struct Room {
          void* start{};
          std::size_t size{};
          std::size_t capacity{};
          bool small() { return small(received_size(no_top, false)); }
          bool small(std::size_t needed) { return (size = needed) > capacity; }
          // The stack grows toward the objects that wait in the unused memory.
          std::size_t grow() {
            capacity = size > 2 * capacity ? size : 2 * capacity;
            if (capacity > static_cast<std::size_t>(unused_end() - unused_start()) - reverse_top) std::terminate();
            return capacity;
          }
        };
        inline Region::Region(const Room& room) : start{room.start}, size{room.size} {}
        inline std::size_t aligned(std::size_t size) {
          return (size + alignof(std::max_align_t) - 1) / alignof(std::max_align_t) * alignof(std::max_align_t);
        }
        inline void* reserve(std::size_t size) {
          unsigned char* start = unused_start() + reverse_top;
          if (aligned(size) > static_cast<std::size_t>(unused_end() - start)) std::terminate();
          reverse_top += aligned(size);
          return start;
        }
        template <typename T>
        std::size_t object_size(const T&) {
          return sizeof(T);
        }
        template <typename T>
        void* copy_object(const T& object, void* place) {
          return std::memcpy(place, &object, sizeof(T));
        }
        template <typename T>
        void run(Record& record, Step step) {
          T& object = *static_cast<T*>(record.object);
          if (step == Step::visit) visit_references(object);
          if (step == Step::copy) record.object = copy_object(object, record.place);
          if (step != Step::finish) return;
          static_cast<Movable&>(object).record = nullptr;
          if (record.hold != nullptr) record.hold(&object);
        }
        inline void run_bytes(Record& record, Step step) {
          if (step == Step::copy) record.object = std::memcpy(record.place, record.object, record.size);
        }
        inline Record* append(void* object, std::size_t size, void (*run)(Record&, Step)) {
          auto* record = static_cast<Record*>(reserve(sizeof(Record)));
          *record = {nullptr, object, object, size, run, nullptr};
          (current.last != nullptr ? current.last->next : current.first) = record;
          return current.last = record;
        }
        inline bool leaves(const void* object) { return !current.staying && used(current.regions, {object}); }
        template <typename T>
        Record* add_record(T* object) {
          return append(object, leaves(object) ? object_size(*object) : 0, run<T>);
        }
        template <typename T>
        void visit(T&) {}
        template <typename T>
        void visit_reference(T*& reference) {
          Record*& record = static_cast<Movable&>(*reference).record;
          if (!current.collecting) {
            if (record != nullptr) reference = static_cast<T*>(record->place);
          } else if (record == nullptr) {
            record = add_record(reference);
          }
        }
        template <typename T>
        void visit(T*& reference) {
          if constexpr (std::is_base_of_v<Movable, T>)
            if (reference != nullptr) visit_reference(reference);
        }
        inline void run_all(Step step) {
          for (Record* record = current.first; record != nullptr; record = record->next)
            if (step != Step::copy || record->size != 0) record->run(*record, step);
        }
        // The exception that goes on needs its area until a rescue clause ends, so an object that only the exception
        // refers to stays there. An object that a variable refers to too has moved, and the exception follows it.
        struct Raised {
          void (*visit_exception)();
        };
        inline void visit(Raised& raised) {
          if (!current.collecting) return raised.visit_exception();
          run_all(Step::visit);
          current.staying = true;
          raised.visit_exception();
        }
        template <typename T>
        void visit_exception(T* exception) {
          T* object = moved_exception(exception);
          visit(object);
          if (object != exception) moved = {exception, object};
        }
        template <typename... Roots>
        void copy_all(Roots&... roots) {
          run_all(Step::copy);
          run_all(Step::visit);
          (visit(roots), ...);
        }
        // The bytes of a string follow it in the records, and move without it when the string itself stays.
        inline bool alone(const Record& record, const Record* previous) {
          return record.run == run_bytes && previous->size == 0;
        }
        template <typename... Roots>
        void leave(std::initializer_list<Region> regions, Roots&&... roots) {
          current = {regions, true, false, nullptr, nullptr, reverse_top};
          (visit(roots), ...);
          run_all(Step::visit);
          current.collecting = false;
          for (Record* record = current.first; record != nullptr; record = record->next)
            if (record->size != 0) record->place = reserve(record->size);
          copy_all(roots...);
        }
        // Bytes that move alone go to the area of the exceptions when the function that receives them put their string
        // there, above the top where the function started. The bytes for a string of a caller go to the room, since the
        // function gives back what it takes in the area while the caller still has the string.
        inline bool goes_to_exceptions(const Record& record, const Record* previous, std::size_t top, bool raising) {
          // The argument alone does not tell g++ that a program that raises nothing never takes this way.
          return moving::raising && (alone(record, previous) ? raised(previous->object, top) : raising);
        }
        inline std::size_t received_size(std::size_t top, bool raising) {
          std::size_t size = 0;
          const Record* previous = nullptr;
          for (Record* record = current.first; record != nullptr; previous = std::exchange(record, record->next)) {
            if (record->size == 0 || goes_to_exceptions(*record, previous, top, raising)) continue;
            size += aligned(record->size);
          }
          return size;
        }
        inline void place_all(Room& room, std::size_t top, bool raising) {
          auto* place = static_cast<unsigned char*>(room.start);
          const Record* previous = nullptr;
          for (Record* record = current.first; record != nullptr; previous = std::exchange(record, record->next)) {
            if (record->size == 0) continue;
            if (goes_to_exceptions(*record, previous, top, raising)) {
              std::size_t alignment = record->run == run_bytes ? 1 : alignof(std::max_align_t);
              record->place = allocate_exception_bytes(record->size, alignment);
            } else {
              record->place = place;
              place += aligned(record->size);
            }
          }
        }
        template <typename... Roots>
        void receive_all(Room& room, std::size_t top, bool raising, Roots&&... roots) {
          place_all(room, top, raising);
          copy_all(roots...);
          run_all(Step::finish);
          reverse_top = current.start;
          current = {};
        }
        template <typename... Roots>
        void receive(Room& room, Roots&&... roots) {
          receive_all(room, no_top, false, roots...);
        }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("moving.hpp")).to eq(moving_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("9\n") }
    end

    context "with a loop in a method that keeps objects in the instance variables of its receiver" do
      let(:fixture) { "loop_that_keeps_objects_in_instance_variables" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("0\n3\n") }
    end

    context "with a loop that keeps objects behind variables that may be nil and in the elements of an array" do
      let(:fixture) { "loop_that_keeps_objects_behind_nil_and_in_array" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n3\n4\n") }
    end

    context "with a recursive method that returns the objects it creates" do
      let(:fixture) { "recursive_method_that_returns_objects_it_creates" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n") }
    end

    context "with a machine that has no memory left for the objects that a recursive method returns" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :value, :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        def build(count)
          return if count < 1
          Node.new(count, build(count - 1))
        end
        show(1)
        list = build(3)
        show(2)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); std::fflush(stdout); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP
      let(:unused_memory_text) { <<~CPP }
        #include "moving.hpp"
        alignas(std::max_align_t) static unsigned char memory[64];
        unsigned char* BareRuby::moving::unused_start() { return memory; }
        unsigned char* BareRuby::moving::unused_end() { return memory + sizeof(memory); }
      CPP
      let(:native_files) { { "native.cpp" => native_text, "unused_memory.cpp" => unused_memory_text } }

      let(:expected_output) { "1\nterminate called without an active exception\n" }

      it { expect(program_output({ **files, **native_files })).to eq(expected_output) }
    end

    context "with recursive methods that return objects that refer to one another" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Tree
          attr_accessor :number, :left, :right, :parent
          def initialize(number)
            @number = number
            @left = nil
            @right = nil
            @parent = nil
          end
        end
        def grow(depth)
          return if depth == 0
          tree = Tree.new(depth)
          left = grow(depth - 1)
          right = grow(depth - 1)
          tree.left = left
          tree.right = right
          left.parent = tree if left
          right.parent = left if right
          tree
        end
        def shared(depth)
          tree = Tree.new(depth)
          tree.parent = tree
          return tree if depth == 0
          below = shared(depth - 1)
          tree.left = below
          tree.right = below
          tree
        end
        def total(tree) = tree ? tree.number + total(tree.left) + total(tree.right) : 0
        tree = grow(3)
        show(total(tree))
        left = tree.left if tree
        right = tree.right if tree
        right.number = 7 if right
        beside = right.parent if right
        beside.number = 9 if beside
        above = left.parent if left
        show(total(above))
        top = shared(2)
        left = top.left
        left.number = 5 if left
        show(total(top))
        itself = top.parent
        show(itself.number) if itself
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      let(:expected_output) { <<~TEXT }
        11
        23
        12
        2
      TEXT

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with recursive methods that store the objects they create" do
      let(:fixture) { "recursive_methods_that_store_objects_they_create" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n11\n9\n") }
    end

    context "with constructors that create objects of their own class for their instance variables" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Tree
          attr_reader :left, :right, :depth
          def initialize(depth)
            @depth = depth
            @left = 0 < depth ? Tree.new(depth - 1) : nil
            @right = 1 < depth ? Tree.new(depth - 2) : nil
          end
        end
        class Registry
          @trees = nil
          def self.trees = @trees
          def self.plant(depth)
            @trees = Tree.new(depth)
            plant(depth - 1) if 0 < depth
            @trees = Tree.new(depth) if 2 < depth
          end
        end
        def total(tree) = tree ? tree.depth + total(tree.left) + total(tree.right) : 0
        show(total(Tree.new(4)))
        Registry.plant(3)
        show(total(Registry.trees))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("14\n7\n") }
    end

    context "with methods that return the objects they receive from a recursive method or a super" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number
          attr_accessor :following
          def initialize(number)
            @number = number
            @following = nil
          end
        end
        class Builder
          def build(count)
            return if count == 0
            node = Node.new(count)
            node.following = build(count - 1)
            node
          end
        end
        class Doubler < Builder
          def build(count)
            first = super(count)
            second = super
            node = Node.new(100)
            node.following = first
            last = first
            while last
              following = last.following
              break unless following
              last = following
            end
            last.following = second if last
            node
          end
        end
        def wrapped(builder, count)
          list = builder&.build(count)
          list ? list : Node.new(7)
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        show(total(wrapped(Builder.new, 3)))
        doubled = wrapped(Doubler.new, 1)
        other = wrapped(Builder.new, 0)
        show(total(doubled))
        show(total(other))
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("6\n302\n7\n") }
    end

    context "with recursive methods that return arrays and ranges" do
      let(:fixture) { "recursive_methods_that_return_arrays_and_ranges" }

      let(:array_text) { <<~CPP }
        #pragma once
        #include <array>
        #include <cstdint>
        #include "moving.hpp"
        namespace BareRuby {
        template <typename T>
        struct Array : moving::Movable {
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
            array = {{}, elements.data(), Capacity};
            return &array;
          }
        };
        template <typename T>
        constexpr std::size_t elements_offset() {
          return (sizeof(Array<T>) + alignof(T) - 1) / alignof(T) * alignof(T);
        }
        template <typename T>
        std::size_t object_size(const Array<T>& array) {
          return elements_offset<T>() + array.length * sizeof(T);
        }
        template <typename T>
        void* copy_object(const Array<T>& array, void* place) {
          auto* copy = static_cast<Array<T>*>(std::memcpy(place, &array, sizeof(Array<T>)));
          void* elements = static_cast<unsigned char*>(place) + elements_offset<T>();
          copy->elements = static_cast<T*>(std::memcpy(elements, array.elements, array.length * sizeof(T)));
          return copy;
        }
        template <typename T>
        void visit_references(Array<T>& array) {
          for (int32_t index = 0; index < array.length; index++) moving::visit(array.elements[index]);
        }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(files.fetch("array.hpp")).to eq(array_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("8\n23\n7\n4\n") }
    end

    context "with a native method that reads the objects that a recursive method returns" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :total, function: :total, returns: Int, parameters: { link: Link }
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Link
          def initialize(values, following)
            @values = values
            @following = following
          end
        end
        def link(count) = count == 0 ? nil : Link.new([count, 10], link(count - 1))
        links = link(4)
        show(total(links)) if links
      RUBY

      let(:expected_objects) { <<~CPP }
        #pragma once
        #include <cstdint>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"

        namespace BareRuby::aot {
        struct Link;
        struct Link : ::BareRuby::moving::Movable {
          ::BareRuby::Array<int32_t>* values{};
          ::BareRuby::aot::Link* following{};
        };
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        int32_t BareRuby::Object::total(BareRuby::aot::Link* link) {
          if (link == nullptr) return 0;
          return link->values->elements[0] * link->values->elements[1] + total(link->following);
        }
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("objects.hpp")).to eq(expected_objects) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("100\n") }
    end

    context "with a loop that links each object it creates to the ones before it" do
      let(:fixture) { "loop_that_links_each_object_it_creates_to_ones_before_it" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n") }
    end

    context "with a million runs of a loop that keeps no more than a few of the objects it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :%, function: :modulo, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        head = nil
        i = 0
        while i < 1000000
          head = Node.new(i, i % 7 == 0 ? nil : head)
          i += 1
        end
        count = 0
        while head
          count += 1
          show(head.number)
          head = head.following
        end
        show(count)
      RUBY

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        int32_t BareRuby::Integer::modulo(int32_t value, int32_t other) { return value % other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("999999\n1\n") }
    end

    context "with a loop that joins the string of the run before it" do
      let(:fixture) { "loop_that_joins_string_of_run_before_it" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("ababab\n") }
    end

    context "with loops that a next, a break, a return or their conditions leave" do
      let(:fixture) { "loops_that_next_break_return_or_their_conditions_leave" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      let(:expected_output) { <<~TEXT }
        966
        116
        42
        98
        46
        456
      TEXT

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with exceptions that a global variable keeps after the program handles them" do
      let(:fixture) { "exceptions_that_global_variable_keeps" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n0\n0\n4\n5\n") }
    end

    context "with interpolated values whose to_s stores the objects that a recursive method creates" do
      let(:fixture) { "interpolated_values_whose_to_s_stores_objects" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        void BareRuby::Object::print(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("tag tag\n1\n2\n1\n2\n3\n") }
    end

    context "with a loop whose operations raise exceptions that a global variable keeps" do
      let(:fixture) { "loop_whose_operations_raise_exceptions" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n1\n3\n") }
    end

    context "with a loop that reads the exceptions that a global variable keeps and may raise another one" do
      let(:fixture) { "loop_that_reads_exceptions_and_may_raise_another_one" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n5\n3\n") }
    end

    context "with jumps that go through ensure clauses in a loop that keeps the objects it creates" do
      let(:fixture) { "jumps_through_ensure_clauses_in_loop" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n12\n13\n4\n4\n3\n2\n1\n") }
    end

    context "with a recursive method that returns the objects it creates through an ensure clause" do
      let(:fixture) { "recursive_method_that_returns_through_ensure_clause" }

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { is_expected.to eq(expected_source) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n11\n12\n13\n3\n2\n1\n") }
    end
  end
end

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

    context "with a loop that keeps one of the objects it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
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
        class Reading
          attr_reader :value
          def initialize(value)
            @value = value
          end
        end
        def at(i) = i < 2 ? i : 11 - i
        i = 0
        max = nil
        while i < 5
          reading = Reading.new(at(i))
          if max
            max = reading if max.value < reading.value
          else
            max = reading
          end
          i += 1
        end
        show(max.value) if max
      RUBY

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
          return raising && Region{&exception_area[top], sizeof(exception_area) - top}.contains(object);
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
          return alone(record, previous) ? raised(previous->object, top) : raising;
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

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Reading_1;
        struct Object {};
        struct Reading_1 {
          ::BareRuby::Nilable<int32_t> value{};
        };
        ::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1*, int32_t);
        ::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1*);
        int32_t initialize_4(::BareRuby::aot::Reading_1*, int32_t);
        int32_t at_5(::BareRuby::aot::Object*, int32_t);
        ::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1* region_6, int32_t forwarded_7) {
          *region_6 = ::BareRuby::aot::Reading_1{};
          ::BareRuby::aot::initialize_4(region_6, forwarded_7);
          return region_6;
        }
        ::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1* self_8) {
          return self_8->value;
        }
        int32_t initialize_4(::BareRuby::aot::Reading_1* self_9, int32_t value_10) {
          return (self_9->value = ::BareRuby::Nilable<int32_t>{true, value_10}).value;
        }
        int32_t at_5(::BareRuby::aot::Object* self_11, int32_t i_12) {
          if (::BareRuby::Integer::less(i_12, 2)) {
            return i_12;
          } else {
            return ::BareRuby::Integer::minus(11, i_12);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_13{&main_object};
            int32_t i_14{};
            ::BareRuby::aot::Reading_1* max_15{};
            ::BareRuby::aot::Reading_1* reading_16{};
            int32_t arg_19{};
            std::size_t choice_20{};
            ::BareRuby::aot::Reading_1* arg_21{};
            ::BareRuby::Nilable<int32_t> arg_22{};
            ::BareRuby::Nilable<int32_t> arg_23{};
            ::BareRuby::aot::Reading_1* arg_24{};
            ::BareRuby::Nilable<int32_t> arg_25{};
            ::BareRuby::aot::Reading_1 region_17{};
            ::BareRuby::aot::Reading_1 region_18{};
            i_14 = 0;
            max_15 = nullptr;
            while (::BareRuby::Integer::less(i_14, 5)) {
              arg_19 = ::BareRuby::aot::at_5(self_13, i_14);
              choice_20 = ::BareRuby::moving::unused({{&region_17}, {&region_18}}, {max_15});
              reading_16 = ::BareRuby::aot::new_2(::BareRuby::moving::chosen({&region_17, &region_18}, choice_20), \
        arg_19);
              if (max_15 != nullptr) {
                if ((arg_22 = (arg_21 = max_15, (arg_21 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_3(arg_21)), arg_23 = ::BareRuby::aot::value_3(reading_16), (arg_22.present ? \
        static_cast<void>(0) : std::terminate()), (arg_23.present ? ::BareRuby::Integer::less(arg_22.value, \
        arg_23.value) : (std::terminate(), bool{})))) {
                  max_15 = reading_16;
                }
              } else {
                max_15 = reading_16;
              }
              i_14 = ::BareRuby::Integer::plus(i_14, 1);
            }
            if (max_15 != nullptr) {
              (arg_25 = (arg_24 = max_15, (arg_24 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_3(arg_24)), (arg_25.present ? static_cast<void>(::BareRuby::Object::show(arg_25.value)) \
        : std::terminate()));
            }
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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(files.fetch("moving.hpp")).to eq(moving_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("9\n") }
    end

    context "with a loop in a method that keeps objects in the instance variables of its receiver" do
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
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Unit
          attr_reader :scale
          def initialize(scale)
            @scale = scale
          end
        end
        class Reading
          attr_reader :unit
          def initialize(scale)
            @unit = Unit.new(scale)
          end
        end
        class Sensor
          attr_reader :first, :last
          def poll(count)
            i = 0
            while i < count
              reading = Reading.new(i)
              @first = reading if i < 1
              @last = reading
              i += 1
            end
          end
        end
        sensor = Sensor.new
        sensor.poll(4)
        first = sensor.first
        last = sensor.last
        show(first.unit.scale) if first
        show(last.unit.scale) if last
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Sensor_1;
        struct Reading_2;
        struct Unit_3;
        struct Object {};
        struct Sensor_1 {
          ::BareRuby::aot::Reading_2* first{};
          ::BareRuby::aot::Reading_2* last{};
        };
        struct Reading_2 {
          ::BareRuby::aot::Unit_3* unit{};
        };
        struct Unit_3 {
          ::BareRuby::Nilable<int32_t> scale{};
        };
        void initialize_4(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3*);
        int32_t initialize_9(::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2*);
        ::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2*, ::BareRuby::aot::Unit_3*, int32_t);
        ::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1*);
        ::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1*);
        void poll_14(::BareRuby::aot::Sensor_1*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, \
        ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, ::BareRuby::aot::Reading_2*, \
        ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, ::BareRuby::aot::Unit_3*, \
        ::BareRuby::aot::Unit_3*, int32_t);
        void initialize_4(::BareRuby::aot::Sensor_1* self_15) {
        }
        ::BareRuby::aot::Sensor_1* new_5(::BareRuby::aot::Sensor_1* region_16) {
          *region_16 = ::BareRuby::aot::Sensor_1{};
          ::BareRuby::aot::initialize_4(region_16);
          return region_16;
        }
        ::BareRuby::aot::Reading_2* new_6(::BareRuby::aot::Reading_2* region_17, ::BareRuby::aot::Unit_3* region_18, \
        int32_t forwarded_19) {
          *region_17 = ::BareRuby::aot::Reading_2{};
          ::BareRuby::aot::initialize_11(region_17, region_18, forwarded_19);
          return region_17;
        }
        ::BareRuby::aot::Unit_3* new_7(::BareRuby::aot::Unit_3* region_20, int32_t forwarded_21) {
          *region_20 = ::BareRuby::aot::Unit_3{};
          ::BareRuby::aot::initialize_9(region_20, forwarded_21);
          return region_20;
        }
        ::BareRuby::Nilable<int32_t> scale_8(::BareRuby::aot::Unit_3* self_22) {
          return self_22->scale;
        }
        int32_t initialize_9(::BareRuby::aot::Unit_3* self_23, int32_t scale_24) {
          return (self_23->scale = ::BareRuby::Nilable<int32_t>{true, scale_24}).value;
        }
        ::BareRuby::aot::Unit_3* unit_10(::BareRuby::aot::Reading_2* self_25) {
          return self_25->unit;
        }
        ::BareRuby::aot::Unit_3* initialize_11(::BareRuby::aot::Reading_2* self_26, ::BareRuby::aot::Unit_3* \
        region_27, int32_t scale_28) {
          return (self_26->unit = ::BareRuby::aot::new_7(region_27, scale_28));
        }
        ::BareRuby::aot::Reading_2* first_12(::BareRuby::aot::Sensor_1* self_29) {
          return self_29->first;
        }
        ::BareRuby::aot::Reading_2* last_13(::BareRuby::aot::Sensor_1* self_30) {
          return self_30->last;
        }
        void poll_14(::BareRuby::aot::Sensor_1* self_31, ::BareRuby::aot::Reading_2* region_32, \
        ::BareRuby::aot::Reading_2* region_33, ::BareRuby::aot::Reading_2* region_34, ::BareRuby::aot::Reading_2* \
        region_35, ::BareRuby::aot::Reading_2* region_36, ::BareRuby::aot::Unit_3* region_37, ::BareRuby::aot::Unit_3* \
        region_38, ::BareRuby::aot::Unit_3* region_39, ::BareRuby::aot::Unit_3* region_40, ::BareRuby::aot::Unit_3* \
        region_41, int32_t count_42) {
          int32_t i_43{};
          ::BareRuby::aot::Reading_2* reading_44{};
          int32_t arg_45{};
          int32_t arg_46{};
          int32_t arg_47{};
          std::size_t choice_48{};
          i_43 = 0;
          while ((arg_45 = i_43, arg_46 = count_42, ::BareRuby::Integer::less(arg_45, arg_46))) {
            arg_47 = i_43;
            choice_48 = ::BareRuby::moving::unused({{region_32, region_37}, {region_33, region_38}, {region_34, \
        region_39}, {region_35, region_40}, {region_36, region_41}}, {self_31->first, self_31->last, (self_31->first \
        != nullptr ? self_31->first->unit : nullptr), (self_31->last != nullptr ? self_31->last->unit : nullptr)});
            reading_44 = ::BareRuby::aot::new_6(::BareRuby::moving::chosen({region_32, region_33, region_34, \
        region_35, region_36}, choice_48), ::BareRuby::moving::chosen({region_37, region_38, region_39, region_40, \
        region_41}, choice_48), arg_47);
            if (::BareRuby::Integer::less(i_43, 1)) {
              self_31->first = reading_44;
            }
            self_31->last = reading_44;
            i_43 = ::BareRuby::Integer::plus(i_43, 1);
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::aot::Object* self_49{&main_object};
            ::BareRuby::aot::Sensor_1* sensor_50{};
            ::BareRuby::aot::Reading_2* first_51{};
            ::BareRuby::aot::Reading_2* last_52{};
            ::BareRuby::aot::Reading_2* arg_64{};
            ::BareRuby::aot::Unit_3* arg_65{};
            ::BareRuby::Nilable<int32_t> arg_66{};
            ::BareRuby::aot::Reading_2* arg_67{};
            ::BareRuby::aot::Unit_3* arg_68{};
            ::BareRuby::Nilable<int32_t> arg_69{};
            ::BareRuby::aot::Sensor_1 region_53{};
            ::BareRuby::aot::Reading_2 region_54{};
            ::BareRuby::aot::Reading_2 region_55{};
            ::BareRuby::aot::Reading_2 region_56{};
            ::BareRuby::aot::Reading_2 region_57{};
            ::BareRuby::aot::Reading_2 region_58{};
            ::BareRuby::aot::Unit_3 region_59{};
            ::BareRuby::aot::Unit_3 region_60{};
            ::BareRuby::aot::Unit_3 region_61{};
            ::BareRuby::aot::Unit_3 region_62{};
            ::BareRuby::aot::Unit_3 region_63{};
            sensor_50 = ::BareRuby::aot::new_5(&region_53);
            ::BareRuby::aot::poll_14(sensor_50, &region_54, &region_55, &region_56, &region_57, &region_58, \
        &region_59, &region_60, &region_61, &region_62, &region_63, 4);
            first_51 = ::BareRuby::aot::first_12(sensor_50);
            last_52 = ::BareRuby::aot::last_13(sensor_50);
            if (first_51 != nullptr) {
              (arg_66 = (arg_65 = (arg_64 = first_51, (arg_64 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::unit_10(arg_64)), (arg_65 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::scale_8(arg_65)), (arg_66.present ? static_cast<void>(::BareRuby::Object::show(arg_66.value)) \
        : std::terminate()));
            }
            if (last_52 != nullptr) {
              (arg_69 = (arg_68 = (arg_67 = last_52, (arg_67 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::unit_10(arg_67)), (arg_68 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::scale_8(arg_68)), (arg_69.present ? static_cast<void>(::BareRuby::Object::show(arg_69.value)) \
        : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("0\n3\n") }
    end

    context "with a loop that keeps objects behind variables that may be nil and in the elements of an array" do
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
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Array
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Item
          attr_reader :number
          def initialize(number)
            @number = number
          end
        end
        class Box
          attr_accessor :item
        end
        class Shelf
          attr_accessor :box
        end
        class Counter
          @best = nil
          def self.best = @best
          def self.best=(item)
            @best = item
          end
        end
        shelf = Shelf.new
        items = [nil, Item.new(9)]
        i = 0
        while i < 6
          item = Item.new(i)
          shelf.box = Box.new if i == 1
          box = shelf.box
          box.item = item if box && i < 3
          items[0] = item if i == 3
          Counter.best = item if i == 4
          i += 1
        end
        box = shelf.box
        kept = box.item if box
        show(kept.number) if kept
        first = items[0]
        show(first.number) if first
        best = Counter.best
        show(best.number) if best
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Shelf_1;
        struct Item_2;
        struct Box_3;
        struct Object {};
        struct Shelf_1 {
          ::BareRuby::aot::Box_3* box{};
        };
        struct Item_2 {
          ::BareRuby::Nilable<int32_t> number{};
        };
        struct Box_3 {
          ::BareRuby::aot::Item_2* item{};
        };
        ::BareRuby::aot::Item_2* best_19{};
        void initialize_4(::BareRuby::aot::Shelf_1*);
        void initialize_5(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1*);
        ::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2*, int32_t);
        ::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t);
        ::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>*, int32_t, \
        ::BareRuby::aot::Item_2*);
        ::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2*);
        int32_t initialize_12(::BareRuby::aot::Item_2*, int32_t);
        ::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3*, ::BareRuby::aot::Item_2*);
        ::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1*);
        ::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1*, ::BareRuby::aot::Box_3*);
        ::BareRuby::aot::Item_2* best_17();
        ::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2*);
        void initialize_4(::BareRuby::aot::Shelf_1* self_20) {
        }
        void initialize_5(::BareRuby::aot::Box_3* self_21) {
        }
        ::BareRuby::aot::Shelf_1* new_6(::BareRuby::aot::Shelf_1* region_22) {
          *region_22 = ::BareRuby::aot::Shelf_1{};
          ::BareRuby::aot::initialize_4(region_22);
          return region_22;
        }
        ::BareRuby::aot::Item_2* new_7(::BareRuby::aot::Item_2* region_23, int32_t forwarded_24) {
          *region_23 = ::BareRuby::aot::Item_2{};
          ::BareRuby::aot::initialize_12(region_23, forwarded_24);
          return region_23;
        }
        ::BareRuby::aot::Box_3* new_8(::BareRuby::aot::Box_3* region_25) {
          *region_25 = ::BareRuby::aot::Box_3{};
          ::BareRuby::aot::initialize_5(region_25);
          return region_25;
        }
        ::BareRuby::aot::Item_2* aref_9(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_26, int32_t index_27) {
          ::BareRuby::aot::Item_2** element_28{};
          return (element_28 = self_26->at(index_27), element_28 != nullptr ? *element_28 : nullptr);
        }
        ::BareRuby::aot::Item_2* aset_10(::BareRuby::Array<::BareRuby::aot::Item_2*>* self_29, int32_t index_30, \
        ::BareRuby::aot::Item_2* value_31) {
          int32_t arg_32{};
          ::BareRuby::aot::Item_2* arg_33{};
          ::BareRuby::aot::Item_2** element_34{};
          return (arg_32 = index_30, arg_33 = value_31, element_34 = self_29->at(arg_32), (element_34 != nullptr ? \
        static_cast<void>(0) : std::terminate()), *element_34 = arg_33, arg_33);
        }
        ::BareRuby::Nilable<int32_t> number_11(::BareRuby::aot::Item_2* self_35) {
          return self_35->number;
        }
        int32_t initialize_12(::BareRuby::aot::Item_2* self_36, int32_t number_37) {
          return (self_36->number = ::BareRuby::Nilable<int32_t>{true, number_37}).value;
        }
        ::BareRuby::aot::Item_2* item_13(::BareRuby::aot::Box_3* self_38) {
          return self_38->item;
        }
        ::BareRuby::aot::Item_2* item_set_14(::BareRuby::aot::Box_3* self_39, ::BareRuby::aot::Item_2* forwarded_40) {
          return (self_39->item = forwarded_40);
        }
        ::BareRuby::aot::Box_3* box_15(::BareRuby::aot::Shelf_1* self_41) {
          return self_41->box;
        }
        ::BareRuby::aot::Box_3* box_set_16(::BareRuby::aot::Shelf_1* self_42, ::BareRuby::aot::Box_3* forwarded_43) {
          return (self_42->box = forwarded_43);
        }
        ::BareRuby::aot::Item_2* best_17() {
          return best_19;
        }
        ::BareRuby::aot::Item_2* best_set_18(::BareRuby::aot::Item_2* item_44) {
          return (best_19 = item_44);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::Item_2 region_45{};
          ::BareRuby::aot::Item_2 region_46{};
          ::BareRuby::aot::Item_2 region_47{};
          ::BareRuby::aot::Item_2 region_48{};
          ::BareRuby::aot::Item_2 region_49{};
          ::BareRuby::aot::Item_2 region_50{};
          {
            ::BareRuby::aot::Object* self_51{&main_object};
            ::BareRuby::aot::Shelf_1* shelf_52{};
            ::BareRuby::Array<::BareRuby::aot::Item_2*>* items_53{};
            int32_t i_54{};
            ::BareRuby::aot::Item_2* item_55{};
            ::BareRuby::aot::Box_3* box_56{};
            ::BareRuby::aot::Item_2* kept_57{};
            ::BareRuby::aot::Item_2* first_58{};
            ::BareRuby::aot::Item_2* best_59{};
            int32_t arg_65{};
            std::size_t choice_66{};
            ::BareRuby::aot::Shelf_1* arg_67{};
            ::BareRuby::aot::Box_3* arg_68{};
            std::size_t choice_69{};
            ::BareRuby::aot::Box_3* arg_70{};
            ::BareRuby::aot::Item_2* arg_71{};
            ::BareRuby::Array<::BareRuby::aot::Item_2*>* arg_72{};
            ::BareRuby::aot::Item_2* arg_73{};
            ::BareRuby::aot::Box_3* arg_74{};
            ::BareRuby::aot::Item_2* arg_75{};
            ::BareRuby::Nilable<int32_t> arg_76{};
            ::BareRuby::aot::Item_2* arg_77{};
            ::BareRuby::Nilable<int32_t> arg_78{};
            ::BareRuby::aot::Item_2* arg_79{};
            ::BareRuby::Nilable<int32_t> arg_80{};
            ::BareRuby::aot::Shelf_1 region_60{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Item_2*, 2> region_61{};
            ::BareRuby::aot::Item_2 region_62{};
            ::BareRuby::aot::Box_3 region_63{};
            ::BareRuby::aot::Box_3 region_64{};
            {
              ::BareRuby::aot::best_19 = nullptr;
            }
            shelf_52 = ::BareRuby::aot::new_6(&region_60);
            items_53 = region_61.assign({nullptr, ::BareRuby::aot::new_7(&region_62, 9)});
            i_54 = 0;
            while (::BareRuby::Integer::less(i_54, 6)) {
              arg_65 = i_54;
              choice_66 = ::BareRuby::moving::unused({{&region_45}, {&region_46}, {&region_47}, {&region_48}, \
        {&region_49}, {&region_50}}, {(shelf_52 != nullptr && shelf_52->box != nullptr ? shelf_52->box->item : \
        nullptr), (items_53 != nullptr && items_53->at(0) != nullptr ? *items_53->at(0) : nullptr), (items_53 != \
        nullptr && items_53->at(1) != nullptr ? *items_53->at(1) : nullptr), kept_57, ::BareRuby::aot::best_19});
              item_55 = ::BareRuby::aot::new_7(::BareRuby::moving::chosen({&region_45, &region_46, &region_47, \
        &region_48, &region_49, &region_50}, choice_66), arg_65);
              if (::BareRuby::Integer::same(i_54, 1)) {
                arg_67 = shelf_52;
                choice_69 = ::BareRuby::moving::unused({{&region_63}, {&region_64}}, {(shelf_52 != nullptr ? \
        shelf_52->box : nullptr)});
                arg_68 = ::BareRuby::aot::new_8(::BareRuby::moving::chosen({&region_63, &region_64}, choice_69));
                ::BareRuby::aot::box_set_16(arg_67, arg_68);
              }
              box_56 = ::BareRuby::aot::box_15(shelf_52);
              if (((box_56 != nullptr ? static_cast<uint8_t>(::BareRuby::Integer::less(i_54, 3)) : 2)) == 1) {
                (arg_70 = box_56, arg_71 = item_55, (arg_70 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::item_set_14(arg_70, arg_71));
              }
              if (::BareRuby::Integer::same(i_54, 3)) {
                (arg_72 = items_53, arg_73 = item_55, ::BareRuby::aot::aset_10(arg_72, 0, arg_73));
              }
              if (::BareRuby::Integer::same(i_54, 4)) {
                ::BareRuby::aot::best_set_18(item_55);
              }
              i_54 = ::BareRuby::Integer::plus(i_54, 1);
            }
            box_56 = ::BareRuby::aot::box_15(shelf_52);
            if (box_56 != nullptr) {
              kept_57 = (arg_74 = box_56, (arg_74 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::item_13(arg_74));
            }
            if (kept_57 != nullptr) {
              (arg_76 = (arg_75 = kept_57, (arg_75 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_75)), (arg_76.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_76.value)) : std::terminate()));
            }
            first_58 = ::BareRuby::aot::aref_9(items_53, 0);
            if (first_58 != nullptr) {
              (arg_78 = (arg_77 = first_58, (arg_77 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_77)), (arg_78.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_78.value)) : std::terminate()));
            }
            best_59 = ::BareRuby::aot::best_17();
            if (best_59 != nullptr) {
              (arg_80 = (arg_79 = best_59, (arg_79 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_11(arg_79)), (arg_80.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_80.value)) : std::terminate()));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("2\n3\n4\n") }
    end

    context "with a recursive method that returns the objects it creates" do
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
          attr_accessor :number, :following
          def initialize(number)
            @number = number
            @following = nil
          end
        end
        def build(count)
          return if count == 0
          node = Node.new(count)
          node.following = build(count - 1)
          node
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        show(total(build(4)))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1*, ::BareRuby::aot::Node_1*);
        void initialize_6(::BareRuby::aot::Node_1*, int32_t);
        ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
        int32_t total_8(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_9, int32_t forwarded_10) {
          *region_9 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_6(region_9, forwarded_10);
          return region_9;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_11) {
          return self_11->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
          return self_12->following;
        }
        ::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1* self_13, ::BareRuby::aot::Node_1* \
        forwarded_14) {
          return ((::BareRuby::moving::hold(self_13), self_13->following = forwarded_14));
        }
        void initialize_6(::BareRuby::aot::Node_1* self_15, int32_t number_16) {
          self_15->number = ::BareRuby::Nilable<int32_t>{true, number_16};
          self_15->following = nullptr;
        }
        ::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_17, int32_t count_18) {
          ::BareRuby::moving::Room region_23{};
          ::BareRuby::aot::Node_1* node_19{};
          ::BareRuby::aot::Node_1* value_20{};
          ::BareRuby::aot::Node_1 region_21{};
          ::BareRuby::aot::Node_1* value_22{};
          ::BareRuby::aot::Node_1* arg_24{};
          ::BareRuby::aot::Node_1* arg_25{};
          ::BareRuby::aot::Node_1* received_26{};
          ::BareRuby::moving::Frame frame_27{{&region_21}, {&region_23}};
          if (::BareRuby::Integer::same(count_18, 0)) {
            value_22 = nullptr;
            ::BareRuby::moving::leave({&region_21, region_23}, value_22);
            return value_22;
          }
          node_19 = ::BareRuby::aot::new_2(&region_21, count_18);
          arg_24 = node_19;
          received_26 = ::BareRuby::aot::build_7(self_17, ::BareRuby::Integer::minus(count_18, 1));
          if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
          ::BareRuby::moving::receive(region_23, received_26);
          arg_25 = received_26;
          ::BareRuby::aot::following_set_5(arg_24, arg_25);
          value_20 = node_19;
          ::BareRuby::moving::leave({&region_21, region_23}, value_20);
          return value_20;
        }
        int32_t total_8(::BareRuby::aot::Object* self_28, ::BareRuby::aot::Node_1* node_29) {
          int32_t sum_30{};
          int32_t arg_31{};
          ::BareRuby::aot::Node_1* arg_32{};
          ::BareRuby::Nilable<int32_t> arg_33{};
          ::BareRuby::aot::Node_1* arg_34{};
          sum_30 = 0;
          while (node_29 != nullptr) {
            sum_30 = (arg_31 = sum_30, arg_33 = (arg_32 = node_29, (arg_32 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_3(arg_32)), (arg_33.present ? ::BareRuby::Integer::plus(arg_31, \
        arg_33.value) : (std::terminate(), int32_t{})));
            node_29 = (arg_34 = node_29, (arg_34 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_34));
          }
          return sum_30;
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
        void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_39{};
            ::BareRuby::aot::Object* self_35{&main_object};
            int32_t arg_36{};
            ::BareRuby::aot::Node_1* arg_37{};
            ::BareRuby::aot::Node_1* received_38{};
            received_38 = ::BareRuby::aot::build_7(self_35, 4);
            if (region_39.small()) region_39.start = __builtin_alloca(region_39.grow());
            ::BareRuby::moving::receive(region_39, received_38);
            arg_37 = received_38;
            arg_36 = ::BareRuby::aot::total_8(self_35, arg_37);
            ::BareRuby::Object::show(arg_36);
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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
          attr_reader :number, :following
          def initialize(number, following)
            @number = number
            @following = following
          end
        end
        class List
          attr_accessor :head
          def initialize = @head = nil
          def fill(count)
            return if count == 0
            @head = Node.new(count, @head)
            fill(count - 1)
          end
        end
        def remember(count)
          $latest = Node.new(count, $latest)
          count == 0 ? 0 : remember(count - 1)
        end
        def drain(list, count)
          list.head = Node.new(count, list.head)
          drain(list, count - 1) unless count == 0
          list = List.new
          list.head = nil
        end
        def total(node)
          sum = 0
          while node
            sum += node.number
            node = node.following
          end
          sum
        end
        list = List.new
        list.fill(3)
        show(total(list.head))
        remember(4)
        remember(1)
        show(total($latest))
        drain(list, 2)
        show(total(list.head))
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct List_1;
        struct Node_2;
        struct Object {};
        struct List_1 : ::BareRuby::moving::Movable {
          ::BareRuby::aot::Node_2* head{};
        };
        struct Node_2 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_2* following{};
        };
        ::BareRuby::aot::Node_2* latest_16{};
        void visit_references(List_1& object) {
          ::BareRuby::moving::visit(object.head);
        }
        void visit_references(Node_2& object) {
          ::BareRuby::moving::visit(object.following);
        }
        struct Storages_17 : ::BareRuby::moving::Movable {} storages_17{};
        void visit_references(Storages_17&) {
          ::BareRuby::moving::visit(latest_16);
        }
        ::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1*);
        ::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
        ::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1*);
        ::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1*, ::BareRuby::aot::Node_2*);
        void head_set_10(::BareRuby::aot::List_1*);
        void initialize_11(::BareRuby::aot::List_1*);
        void fill_12(::BareRuby::aot::List_1*, int32_t);
        int32_t remember_13(::BareRuby::aot::Object*, int32_t);
        void drain_14(::BareRuby::aot::Object*, ::BareRuby::aot::List_1*, int32_t);
        int32_t total_15(::BareRuby::aot::Object*, ::BareRuby::aot::Node_2*);
        ::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1* region_18) {
          *region_18 = ::BareRuby::aot::List_1{};
          ::BareRuby::aot::initialize_11(region_18);
          return region_18;
        }
        ::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2* region_19, int32_t forwarded_20, \
        ::BareRuby::aot::Node_2* forwarded_21) {
          int32_t arg_22{};
          ::BareRuby::aot::Node_2* arg_23{};
          arg_22 = forwarded_20;
          arg_23 = forwarded_21;
          *region_19 = ::BareRuby::aot::Node_2{};
          ::BareRuby::aot::initialize_7(region_19, arg_22, arg_23);
          return region_19;
        }
        ::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2* self_24) {
          return self_24->number;
        }
        ::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2* self_25) {
          return self_25->following;
        }
        ::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2* self_26, int32_t number_27, \
        ::BareRuby::aot::Node_2* following_28) {
          self_26->number = ::BareRuby::Nilable<int32_t>{true, number_27};
          return ((::BareRuby::moving::hold(self_26), self_26->following = following_28));
        }
        ::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1* self_29) {
          return self_29->head;
        }
        ::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1* self_30, ::BareRuby::aot::Node_2* forwarded_31) {
          return ((::BareRuby::moving::hold(self_30), self_30->head = forwarded_31));
        }
        void head_set_10(::BareRuby::aot::List_1* self_32) {
          self_32->head = nullptr;
        }
        void initialize_11(::BareRuby::aot::List_1* self_33) {
          self_33->head = nullptr;
        }
        void fill_12(::BareRuby::aot::List_1* self_34, int32_t count_35) {
          ::BareRuby::moving::Room region_37{};
          ::BareRuby::aot::Node_2 region_36{};
          int32_t arg_38{};
          ::BareRuby::aot::Node_2* arg_39{};
          ::BareRuby::moving::Frame frame_40{{&region_36}, {&region_37}};
          if (::BareRuby::Integer::same(count_35, 0)) {
            ::BareRuby::moving::leave({&region_36, region_37});
            return;
          }
          self_34->head = (arg_38 = count_35, arg_39 = self_34->head, ::BareRuby::aot::new_4(&region_36, arg_38, \
        arg_39));
          ::BareRuby::moving::hold(self_34);
          ::BareRuby::aot::fill_12(self_34, ::BareRuby::Integer::minus(count_35, 1));
          if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
          ::BareRuby::moving::receive(region_37);
          ::BareRuby::moving::leave({&region_36, region_37});
          return;
        }
        int32_t remember_13(::BareRuby::aot::Object* self_41, int32_t count_42) {
          ::BareRuby::moving::Room region_48{};
          int32_t value_43{};
          ::BareRuby::aot::Node_2 region_44{};
          int32_t arg_45{};
          ::BareRuby::aot::Node_2* arg_46{};
          int32_t received_47{};
          ::BareRuby::moving::Frame frame_49{{&region_44}, {&region_48}};
          latest_16 = (arg_45 = count_42, arg_46 = latest_16, ::BareRuby::aot::new_4(&region_44, arg_45, arg_46));
          if (::BareRuby::Integer::same(count_42, 0)) {
            value_43 = 0;
          } else {
            received_47 = ::BareRuby::aot::remember_13(self_41, ::BareRuby::Integer::minus(count_42, 1));
            if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
            ::BareRuby::moving::receive(region_48);
            value_43 = received_47;
          }
          ::BareRuby::moving::leave({&region_44, region_48}, &::BareRuby::aot::storages_17);
          return value_43;
        }
        void drain_14(::BareRuby::aot::Object* self_50, ::BareRuby::aot::List_1* list_51, int32_t count_52) {
          ::BareRuby::moving::Room region_61{};
          ::BareRuby::aot::Node_2 region_53{};
          ::BareRuby::aot::List_1 region_54{};
          ::BareRuby::aot::List_1* arg_55{};
          int32_t arg_56{};
          ::BareRuby::aot::Node_2* arg_57{};
          ::BareRuby::aot::Node_2* arg_58{};
          ::BareRuby::aot::List_1* arg_59{};
          int32_t arg_60{};
          ::BareRuby::moving::Frame frame_62{{&region_53, &region_54}, {&region_61}};
          (arg_55 = list_51, arg_58 = (arg_56 = count_52, arg_57 = ::BareRuby::aot::head_8(list_51), \
        ::BareRuby::aot::new_4(&region_53, arg_56, arg_57)), ::BareRuby::aot::head_set_9(arg_55, arg_58));
          if (::BareRuby::Integer::same(count_52, 0)) {
          } else {
            (arg_59 = list_51, arg_60 = ::BareRuby::Integer::minus(count_52, 1), ::BareRuby::aot::drain_14(self_50, \
        arg_59, arg_60));
            if (region_61.small()) region_61.start = __builtin_alloca(region_61.grow());
            ::BareRuby::moving::receive(region_61);
          }
          list_51 = ::BareRuby::aot::new_3(&region_54);
          ::BareRuby::aot::head_set_10(list_51);
          ::BareRuby::moving::leave({&region_53, region_61, &region_54});
          return;
        }
        int32_t total_15(::BareRuby::aot::Object* self_63, ::BareRuby::aot::Node_2* node_64) {
          int32_t sum_65{};
          int32_t arg_66{};
          ::BareRuby::aot::Node_2* arg_67{};
          ::BareRuby::Nilable<int32_t> arg_68{};
          ::BareRuby::aot::Node_2* arg_69{};
          sum_65 = 0;
          while (node_64 != nullptr) {
            sum_65 = (arg_66 = sum_65, arg_68 = (arg_67 = node_64, (arg_67 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_5(arg_67)), (arg_68.present ? ::BareRuby::Integer::plus(arg_66, \
        arg_68.value) : (std::terminate(), int32_t{})));
            node_64 = (arg_69 = node_64, (arg_69 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_6(arg_69));
          }
          return sum_65;
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Node_2>(); drop<::BareRuby::aot::List_1>(); }
        void detach_holders() { detach<::BareRuby::aot::Node_2>(); detach<::BareRuby::aot::List_1>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_73{};
            ::BareRuby::moving::Room region_74{};
            ::BareRuby::moving::Room region_75{};
            ::BareRuby::moving::Room region_76{};
            ::BareRuby::aot::Object* self_70{&main_object};
            ::BareRuby::aot::List_1* list_71{};
            ::BareRuby::aot::List_1 region_72{};
            list_71 = ::BareRuby::aot::new_3(&region_72);
            ::BareRuby::aot::fill_12(list_71, 3);
            if (region_73.small()) region_73.start = __builtin_alloca(region_73.grow());
            ::BareRuby::moving::receive(region_73);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_70, ::BareRuby::aot::head_8(list_71)));
            ::BareRuby::aot::remember_13(self_70, 4);
            if (region_74.small()) region_74.start = __builtin_alloca(region_74.grow());
            ::BareRuby::moving::receive(region_74);
            ::BareRuby::aot::remember_13(self_70, 1);
            if (region_75.small()) region_75.start = __builtin_alloca(region_75.grow());
            ::BareRuby::moving::receive(region_75);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_70, ::BareRuby::aot::latest_16));
            ::BareRuby::aot::drain_14(self_70, list_71, 2);
            if (region_76.small()) region_76.start = __builtin_alloca(region_76.grow());
            ::BareRuby::moving::receive(region_76);
            ::BareRuby::Object::show(::BareRuby::aot::total_15(self_70, ::BareRuby::aot::head_8(list_71)));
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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
        class Array
          def [](index) = Primitive.array_element(index)
        end
        class Range
          def begin = @begin
          def end = @end
        end
        class Pair
          attr_reader :numbers, :span
          def initialize(numbers, span)
            @numbers = numbers
            @span = span
          end
        end
        def pairs(count)
          return [Pair.new([count, 5], count..9), nil] if count == 0
          below = pairs(count - 1)
          [Pair.new([count, 6], (count + 1)...20), below[0]]
        end
        def span(count) = count == 0 ? (1..3) : span(count - 1)
        all = pairs(2)
        first = all[0]
        second = all[1]
        if first
          numbers = first.numbers
          show(numbers[0] + numbers[1])
          ends = first.span
          show(ends.begin + ends.end)
        end
        if second
          others = second.numbers
          show(others[0] + others[1])
        end
        last = span(2)
        show(last.begin + last.end)
      RUBY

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

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "array.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Pair_1;
        struct Range_2;
        struct Object {};
        struct Pair_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Array<int32_t>* numbers{};
          ::BareRuby::aot::Range_2* span{};
        };
        struct Range_2 : ::BareRuby::moving::Movable {
          int32_t begin{};
          int32_t end{};
          bool exclude_end{};
        };
        void visit_references(Pair_1& object) {
          ::BareRuby::moving::visit(object.numbers);
          ::BareRuby::moving::visit(object.span);
        }
        void visit_references(Range_2&) {
        }
        ::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>*, int32_t);
        ::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>*, int32_t);
        int32_t begin_7(::BareRuby::aot::Range_2*);
        int32_t end_8(::BareRuby::aot::Range_2*);
        ::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1*);
        ::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1*);
        ::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1*, ::BareRuby::Array<int32_t>*, \
        ::BareRuby::aot::Range_2*);
        ::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object*, \
        ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>*, ::BareRuby::aot::Pair_1*, \
        ::BareRuby::ArrayRegion<int32_t, 2>*, ::BareRuby::aot::Range_2*, int32_t);
        ::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object*, ::BareRuby::aot::Range_2*, int32_t);
        ::BareRuby::aot::Pair_1* new_3(::BareRuby::aot::Pair_1* region_15, ::BareRuby::Array<int32_t>* forwarded_16, \
        ::BareRuby::aot::Range_2* forwarded_17) {
          ::BareRuby::Array<int32_t>* arg_18{};
          ::BareRuby::aot::Range_2* arg_19{};
          arg_18 = forwarded_16;
          arg_19 = forwarded_17;
          *region_15 = ::BareRuby::aot::Pair_1{};
          ::BareRuby::aot::initialize_11(region_15, arg_18, arg_19);
          return region_15;
        }
        ::BareRuby::aot::Pair_1* new_4(::BareRuby::aot::Pair_1* region_20, ::BareRuby::Array<int32_t>* forwarded_21, \
        ::BareRuby::aot::Range_2* forwarded_22) {
          ::BareRuby::Array<int32_t>* arg_23{};
          ::BareRuby::aot::Range_2* arg_24{};
          arg_23 = forwarded_21;
          arg_24 = forwarded_22;
          *region_20 = ::BareRuby::aot::Pair_1{};
          ::BareRuby::aot::initialize_12(region_20, arg_23, arg_24);
          return region_20;
        }
        ::BareRuby::aot::Pair_1* aref_5(::BareRuby::Array<::BareRuby::aot::Pair_1*>* self_25, int32_t index_26) {
          ::BareRuby::aot::Pair_1** element_27{};
          return (element_27 = self_25->at(index_26), element_27 != nullptr ? *element_27 : nullptr);
        }
        ::BareRuby::Nilable<int32_t> aref_6(::BareRuby::Array<int32_t>* self_28, int32_t index_29) {
          int32_t* element_30{};
          return (element_30 = self_28->at(index_29), element_30 != nullptr ? ::BareRuby::Nilable<int32_t>{true, \
        *element_30} : ::BareRuby::Nilable<int32_t>{});
        }
        int32_t begin_7(::BareRuby::aot::Range_2* self_31) {
          return self_31->begin;
        }
        int32_t end_8(::BareRuby::aot::Range_2* self_32) {
          return self_32->end;
        }
        ::BareRuby::Array<int32_t>* numbers_9(::BareRuby::aot::Pair_1* self_33) {
          return self_33->numbers;
        }
        ::BareRuby::aot::Range_2* span_10(::BareRuby::aot::Pair_1* self_34) {
          return self_34->span;
        }
        ::BareRuby::aot::Range_2* initialize_11(::BareRuby::aot::Pair_1* self_35, ::BareRuby::Array<int32_t>* \
        numbers_36, ::BareRuby::aot::Range_2* span_37) {
          self_35->numbers = numbers_36;
          return (self_35->span = span_37);
        }
        ::BareRuby::aot::Range_2* initialize_12(::BareRuby::aot::Pair_1* self_38, ::BareRuby::Array<int32_t>* \
        numbers_39, ::BareRuby::aot::Range_2* span_40) {
          self_38->numbers = numbers_39;
          ::BareRuby::moving::hold(self_38);
          return ((::BareRuby::moving::hold(self_38), self_38->span = span_40));
        }
        ::BareRuby::Array<::BareRuby::aot::Pair_1*>* pairs_13(::BareRuby::aot::Object* self_41, \
        ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2>* region_42, ::BareRuby::aot::Pair_1* region_43, \
        ::BareRuby::ArrayRegion<int32_t, 2>* region_44, ::BareRuby::aot::Range_2* region_45, int32_t count_46) {
          ::BareRuby::moving::Room region_56{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* below_47{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_48{};
          ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_49{};
          ::BareRuby::aot::Pair_1 region_50{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* value_53{};
          ::BareRuby::Array<int32_t>* arg_54{};
          ::BareRuby::aot::Range_2* arg_55{};
          ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_57{};
          ::BareRuby::Array<int32_t>* arg_58{};
          ::BareRuby::aot::Range_2* arg_59{};
          ::BareRuby::aot::Pair_1* arg_60{};
          ::BareRuby::aot::Pair_1* arg_61{};
          ::BareRuby::moving::Frame frame_62{{&region_49, &region_50}, {&region_56}};
          ::BareRuby::ArrayRegion<int32_t, 2> region_51{};
          ::BareRuby::aot::Range_2 region_52{};
          if (::BareRuby::Integer::same(count_46, 0)) {
            value_53 = region_42->assign({(arg_54 = region_44->assign({count_46, 5}), arg_55 = &(*region_45 = \
        ::BareRuby::aot::Range_2{{}, count_46, 9, false}), ::BareRuby::aot::new_3(region_43, arg_54, arg_55)), \
        nullptr});
            ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_53);
            return value_53;
          }
          received_57 = ::BareRuby::aot::pairs_13(self_41, region_42, region_43, region_44, region_45, \
        ::BareRuby::Integer::minus(count_46, 1));
          if (region_56.small()) region_56.start = __builtin_alloca(region_56.grow());
          ::BareRuby::moving::receive(region_56, received_57);
          below_47 = received_57;
          value_48 = (arg_60 = (arg_58 = region_51.assign({count_46, 6}), arg_59 = &(region_52 = \
        ::BareRuby::aot::Range_2{{}, ::BareRuby::Integer::plus(count_46, 1), 20, true}), \
        ::BareRuby::aot::new_4(&region_50, arg_58, arg_59)), arg_61 = ::BareRuby::aot::aref_5(below_47, 0), \
        ::BareRuby::moving::hold(region_49.assign({arg_60, arg_61})));
          ::BareRuby::moving::leave({region_56, &region_49, &region_50, &region_51, &region_52}, value_48);
          return value_48;
        }
        ::BareRuby::aot::Range_2* span_14(::BareRuby::aot::Object* self_63, ::BareRuby::aot::Range_2* region_64, \
        int32_t count_65) {
          if (::BareRuby::Integer::same(count_65, 0)) {
            return &(*region_64 = ::BareRuby::aot::Range_2{{}, 1, 3, false});
          } else {
            return ::BareRuby::aot::span_14(self_63, region_64, ::BareRuby::Integer::minus(count_65, 1));
          }
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Pair_1>(); drop<::BareRuby::Array<::BareRuby::aot::Pair_1*>>(); }
        void detach_holders() { detach<::BareRuby::aot::Pair_1>(); \
        detach<::BareRuby::Array<::BareRuby::aot::Pair_1*>>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_80{};
            ::BareRuby::aot::Object* self_66{&main_object};
            ::BareRuby::Array<::BareRuby::aot::Pair_1*>* all_67{};
            ::BareRuby::aot::Pair_1* first_68{};
            ::BareRuby::aot::Pair_1* second_69{};
            ::BareRuby::Array<int32_t>* numbers_70{};
            ::BareRuby::aot::Range_2* ends_71{};
            ::BareRuby::Array<int32_t>* others_72{};
            ::BareRuby::aot::Range_2* last_73{};
            ::BareRuby::Array<::BareRuby::aot::Pair_1*>* received_79{};
            ::BareRuby::aot::Pair_1* arg_81{};
            ::BareRuby::Array<int32_t>* arg_82{};
            ::BareRuby::Nilable<int32_t> arg_83{};
            ::BareRuby::Array<int32_t>* arg_84{};
            ::BareRuby::Nilable<int32_t> arg_85{};
            ::BareRuby::aot::Pair_1* arg_86{};
            ::BareRuby::aot::Range_2* arg_87{};
            int32_t arg_88{};
            ::BareRuby::aot::Range_2* arg_89{};
            int32_t arg_90{};
            ::BareRuby::aot::Pair_1* arg_91{};
            ::BareRuby::Array<int32_t>* arg_92{};
            ::BareRuby::Nilable<int32_t> arg_93{};
            ::BareRuby::Array<int32_t>* arg_94{};
            ::BareRuby::Nilable<int32_t> arg_95{};
            int32_t arg_96{};
            int32_t arg_97{};
            ::BareRuby::ArrayRegion<::BareRuby::aot::Pair_1*, 2> region_74{};
            ::BareRuby::aot::Pair_1 region_75{};
            ::BareRuby::ArrayRegion<int32_t, 2> region_76{};
            ::BareRuby::aot::Range_2 region_77{};
            ::BareRuby::aot::Range_2 region_78{};
            received_79 = ::BareRuby::aot::pairs_13(self_66, &region_74, &region_75, &region_76, &region_77, 2);
            if (region_80.small()) region_80.start = __builtin_alloca(region_80.grow());
            ::BareRuby::moving::receive(region_80, received_79);
            all_67 = received_79;
            first_68 = ::BareRuby::aot::aref_5(all_67, 0);
            second_69 = ::BareRuby::aot::aref_5(all_67, 1);
            if (first_68 != nullptr) {
              numbers_70 = (arg_81 = first_68, (arg_81 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::numbers_9(arg_81));
              ::BareRuby::Object::show((arg_83 = (arg_82 = numbers_70, (arg_82 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::aref_6(arg_82, 0)), arg_85 = (arg_84 = numbers_70, (arg_84 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_84, 1)), (arg_83.present ? \
        static_cast<void>(0) : std::terminate()), (arg_85.present ? ::BareRuby::Integer::plus(arg_83.value, \
        arg_85.value) : (std::terminate(), int32_t{}))));
              ends_71 = (arg_86 = first_68, (arg_86 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::span_10(arg_86));
              ::BareRuby::Object::show((arg_88 = (arg_87 = ends_71, (arg_87 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::begin_7(arg_87)), arg_90 = (arg_89 = ends_71, (arg_89 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::end_8(arg_89)), ::BareRuby::Integer::plus(arg_88, \
        arg_90)));
            }
            if (second_69 != nullptr) {
              others_72 = (arg_91 = second_69, (arg_91 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::numbers_9(arg_91));
              ::BareRuby::Object::show((arg_93 = (arg_92 = others_72, (arg_92 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::aref_6(arg_92, 0)), arg_95 = (arg_94 = others_72, (arg_94 != nullptr ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::aot::aref_6(arg_94, 1)), (arg_93.present ? \
        static_cast<void>(0) : std::terminate()), (arg_95.present ? ::BareRuby::Integer::plus(arg_93.value, \
        arg_95.value) : (std::terminate(), int32_t{}))));
            }
            last_73 = ::BareRuby::aot::span_14(self_66, &region_78, 2);
            ::BareRuby::Object::show((arg_96 = ::BareRuby::aot::begin_7(last_73), arg_97 = \
        ::BareRuby::aot::end_8(last_73), ::BareRuby::Integer::plus(arg_96, arg_97)));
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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
        while i < 5
          head = Node.new(i, head)
          i += 1
        end
        sum = 0
        while head
          sum += head.number
          head = head.following
        end
        show(sum)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_6, int32_t forwarded_7, \
        ::BareRuby::aot::Node_1* forwarded_8) {
          int32_t arg_9{};
          ::BareRuby::aot::Node_1* arg_10{};
          arg_9 = forwarded_7;
          arg_10 = forwarded_8;
          *region_6 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_5(region_6, arg_9, arg_10);
          return region_6;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_11) {
          return self_11->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
          return self_12->following;
        }
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_13, int32_t number_14, \
        ::BareRuby::aot::Node_1* following_15) {
          self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14};
          return (self_13->following = following_15);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_23{};
            ::BareRuby::aot::Object* self_16{&main_object};
            ::BareRuby::aot::Node_1* head_17{};
            int32_t i_18{};
            int32_t sum_19{};
            int32_t arg_21{};
            ::BareRuby::aot::Node_1* arg_22{};
            int32_t arg_24{};
            ::BareRuby::aot::Node_1* arg_25{};
            ::BareRuby::Nilable<int32_t> arg_26{};
            ::BareRuby::aot::Node_1* arg_27{};
            head_17 = nullptr;
            i_18 = 0;
            while (::BareRuby::Integer::less(i_18, 5)) {
              ::BareRuby::aot::Node_1 region_20{};
              head_17 = (arg_21 = i_18, arg_22 = head_17, ::BareRuby::aot::new_2(&region_20, arg_21, arg_22));
              i_18 = ::BareRuby::Integer::plus(i_18, 1);
              ::BareRuby::moving::leave({region_23, &region_20}, head_17);
              if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
              ::BareRuby::moving::receive(region_23, head_17);
            }
            sum_19 = 0;
            while (head_17 != nullptr) {
              sum_19 = (arg_24 = sum_19, arg_26 = (arg_25 = head_17, (arg_25 != nullptr ? static_cast<void>(0) : \
        std::terminate()), ::BareRuby::aot::number_3(arg_25)), (arg_26.present ? ::BareRuby::Integer::plus(arg_24, \
        arg_26.value) : (std::terminate(), int32_t{})));
              head_17 = (arg_27 = head_17, (arg_27 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_27));
            }
            ::BareRuby::Object::show(sum_19);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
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
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
        end
        class String
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
        end
        text = ""
        i = 0
        while i < 3
          text = "#{text}ab"
          i += 1
        end
        show(text)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_5{"", 0};
        const ::BareRuby::String string_7{"ab", 2};
        }

        namespace BareRuby::aot {
        struct Object {};
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room contents_9{};
            ::BareRuby::moving::Room contents_10{};
            ::BareRuby::aot::Object* self_1{&main_object};
            ::BareRuby::String* text_2{};
            int32_t i_3{};
            ::BareRuby::String* value_6{};
            std::array<const ::BareRuby::String*, 2> parts_8{};
            ::BareRuby::String region_4{};
            text_2 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_5);
            i_3 = 0;
            while (::BareRuby::Integer::less(i_3, 3)) {
              value_6 = text_2;
              parts_8 = {value_6, &::BareRuby::aot::string_7};
              if (contents_9.small(::BareRuby::joined_length(parts_8))) contents_9.start = \
        __builtin_alloca(contents_9.grow());
              region_4 = ::BareRuby::join(parts_8, contents_9.start);
              text_2 = &region_4;
              i_3 = ::BareRuby::Integer::plus(i_3, 1);
              ::BareRuby::moving::leave({contents_9, contents_10}, text_2);
              if (contents_10.small()) contents_10.start = __builtin_alloca(contents_10.grow());
              ::BareRuby::moving::receive(contents_10, text_2);
            }
            ::BareRuby::Object::show(text_2);
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("ababab\n") }
    end

    context "with loops that a next, a break, a return or their conditions leave" do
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
        def total(node)
          sum = 0
          while node
            sum = sum + sum + node.number
            node = node.following
          end
          sum
        end
        def skipped
          head = nil
          i = 0
          while i < 5
            head = Node.new(i, head)
            i += 1
            next if i == 2
            head = Node.new(1, head)
          end
          total(head)
        end
        def broken
          head = nil
          i = 0
          found = while i < 5
            head = Node.new(i, head)
            break Node.new(3, head) if i == 3
            i += 1
          end
          total(found) + total(head)
        end
        def returned(limit)
          head = nil
          i = 0
          while i < 5
            head = Node.new(i, head)
            return Node.new(4, head) if i == limit
            i += 1
          end
          head
        end
        def tested
          head = nil
          i = 0
          while total(head = Node.new(i, head)) < 40
            head = Node.new(1, head)
            i += 1
          end
          total(head)
        end
        def nested
          rows = nil
          i = 0
          while i < 3
            row = nil
            j = 0
            while j < 3
              row = Node.new(j, row)
              rows = Node.new(i, rows) if j == i
              j += 1
            end
            rows = Node.new(total(row), rows)
            i += 1
          end
          total(rows)
        end
        show(skipped)
        show(broken)
        show(total(returned(2)))
        show(total(returned(7)))
        show(tested)
        show(nested)
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> number{};
          ::BareRuby::aot::Node_1* following{};
        };
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.following);
        }
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        int32_t total_6(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
        int32_t skipped_7(::BareRuby::aot::Object*);
        int32_t broken_8(::BareRuby::aot::Object*);
        ::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*, int32_t);
        int32_t tested_10(::BareRuby::aot::Object*);
        int32_t nested_11(::BareRuby::aot::Object*);
        ::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_12, int32_t forwarded_13, \
        ::BareRuby::aot::Node_1* forwarded_14) {
          int32_t arg_15{};
          ::BareRuby::aot::Node_1* arg_16{};
          arg_15 = forwarded_13;
          arg_16 = forwarded_14;
          *region_12 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_5(region_12, arg_15, arg_16);
          return region_12;
        }
        ::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_17) {
          return self_17->number;
        }
        ::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_18) {
          return self_18->following;
        }
        ::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_19, int32_t number_20, \
        ::BareRuby::aot::Node_1* following_21) {
          self_19->number = ::BareRuby::Nilable<int32_t>{true, number_20};
          return ((::BareRuby::moving::hold(self_19), self_19->following = following_21));
        }
        int32_t total_6(::BareRuby::aot::Object* self_22, ::BareRuby::aot::Node_1* node_23) {
          int32_t sum_24{};
          int32_t arg_25{};
          int32_t arg_26{};
          int32_t arg_27{};
          ::BareRuby::aot::Node_1* arg_28{};
          ::BareRuby::Nilable<int32_t> arg_29{};
          ::BareRuby::aot::Node_1* arg_30{};
          sum_24 = 0;
          while (node_23 != nullptr) {
            sum_24 = (arg_27 = (arg_25 = sum_24, arg_26 = sum_24, ::BareRuby::Integer::plus(arg_25, arg_26)), arg_29 = \
        (arg_28 = node_23, (arg_28 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::number_3(arg_28)), (arg_29.present ? ::BareRuby::Integer::plus(arg_27, arg_29.value) : \
        (std::terminate(), int32_t{})));
            node_23 = (arg_30 = node_23, (arg_30 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::following_4(arg_30));
          }
          return sum_24;
        }
        int32_t skipped_7(::BareRuby::aot::Object* self_31) {
          ::BareRuby::moving::Room region_38{};
          ::BareRuby::aot::Node_1* head_32{};
          int32_t i_33{};
          ::BareRuby::aot::Node_1 region_34{};
          ::BareRuby::aot::Node_1 region_35{};
          int32_t arg_36{};
          ::BareRuby::aot::Node_1* arg_37{};
          ::BareRuby::moving::Frame frame_39{{&region_34, &region_35}, {&region_38}};
          head_32 = nullptr;
          i_33 = 0;
          while (::BareRuby::Integer::less(i_33, 5)) {
            head_32 = (arg_36 = i_33, arg_37 = head_32, ::BareRuby::aot::new_2(&region_34, arg_36, arg_37));
            i_33 = ::BareRuby::Integer::plus(i_33, 1);
            if (::BareRuby::Integer::same(i_33, 2)) {
              ::BareRuby::moving::leave({region_38, &region_34, &region_35}, head_32);
              if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
              ::BareRuby::moving::receive(region_38, head_32);
              ::BareRuby::moving::forget(&region_34);
              ::BareRuby::moving::forget(&region_35);
              continue;
            }
            head_32 = ::BareRuby::aot::new_2(&region_35, 1, head_32);
            ::BareRuby::moving::leave({region_38, &region_34, &region_35}, head_32);
            if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
            ::BareRuby::moving::receive(region_38, head_32);
            ::BareRuby::moving::forget(&region_34);
            ::BareRuby::moving::forget(&region_35);
          }
          return ::BareRuby::aot::total_6(self_31, head_32);
        }
        int32_t broken_8(::BareRuby::aot::Object* self_40) {
          ::BareRuby::moving::Room region_48{};
          ::BareRuby::aot::Node_1* head_41{};
          int32_t i_42{};
          ::BareRuby::aot::Node_1* found_43{};
          ::BareRuby::aot::Node_1 region_44{};
          ::BareRuby::aot::Node_1 region_45{};
          int32_t arg_46{};
          ::BareRuby::aot::Node_1* arg_47{};
          int32_t arg_49{};
          int32_t arg_50{};
          ::BareRuby::moving::Frame frame_51{{&region_44, &region_45}, {&region_48}};
          head_41 = nullptr;
          i_42 = 0;
          while (true) {
            if (!(::BareRuby::Integer::less(i_42, 5))) {
              found_43 = nullptr;
              break;
            }
            head_41 = (arg_46 = i_42, arg_47 = head_41, ::BareRuby::aot::new_2(&region_45, arg_46, arg_47));
            if (::BareRuby::Integer::same(i_42, 3)) {
              found_43 = ::BareRuby::aot::new_2(&region_44, 3, head_41);
              ::BareRuby::moving::leave({region_48, &region_45}, found_43, head_41);
              if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
              ::BareRuby::moving::receive(region_48, found_43, head_41);
              ::BareRuby::moving::forget(&region_45);
              break;
            }
            i_42 = ::BareRuby::Integer::plus(i_42, 1);
            ::BareRuby::moving::leave({region_48, &region_45}, head_41);
            if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
            ::BareRuby::moving::receive(region_48, head_41);
            ::BareRuby::moving::forget(&region_45);
          }
          return (arg_49 = ::BareRuby::aot::total_6(self_40, found_43), arg_50 = ::BareRuby::aot::total_6(self_40, \
        head_41), ::BareRuby::Integer::plus(arg_49, arg_50));
        }
        ::BareRuby::aot::Node_1* returned_9(::BareRuby::aot::Object* self_52, ::BareRuby::aot::Node_1* region_53, \
        int32_t limit_54) {
          ::BareRuby::moving::Room region_64{};
          ::BareRuby::aot::Node_1* head_55{};
          int32_t i_56{};
          ::BareRuby::aot::Node_1* value_57{};
          ::BareRuby::aot::Node_1 region_58{};
          int32_t arg_59{};
          ::BareRuby::aot::Node_1* arg_60{};
          int32_t arg_61{};
          int32_t arg_62{};
          ::BareRuby::aot::Node_1* value_63{};
          ::BareRuby::moving::Frame frame_65{{&region_58}, {&region_64}};
          head_55 = nullptr;
          i_56 = 0;
          while (::BareRuby::Integer::less(i_56, 5)) {
            head_55 = (arg_59 = i_56, arg_60 = head_55, ::BareRuby::aot::new_2(&region_58, arg_59, arg_60));
            if ((arg_61 = i_56, arg_62 = limit_54, ::BareRuby::Integer::same(arg_61, arg_62))) {
              value_63 = ::BareRuby::aot::new_2(region_53, 4, head_55);
              ::BareRuby::moving::leave({region_64, &region_58}, value_63);
              return value_63;
            }
            i_56 = ::BareRuby::Integer::plus(i_56, 1);
            ::BareRuby::moving::leave({region_64, &region_58}, head_55);
            if (region_64.small()) region_64.start = __builtin_alloca(region_64.grow());
            ::BareRuby::moving::receive(region_64, head_55);
            ::BareRuby::moving::forget(&region_58);
          }
          value_57 = head_55;
          ::BareRuby::moving::leave({region_64}, value_57);
          return value_57;
        }
        int32_t tested_10(::BareRuby::aot::Object* self_66) {
          ::BareRuby::moving::Room region_73{};
          ::BareRuby::aot::Node_1* head_67{};
          int32_t i_68{};
          int32_t arg_69{};
          ::BareRuby::aot::Node_1* arg_70{};
          ::BareRuby::aot::Node_1 region_71{};
          ::BareRuby::aot::Node_1 region_72{};
          ::BareRuby::moving::Frame frame_74{{&region_71, &region_72}, {&region_73}};
          head_67 = nullptr;
          i_68 = 0;
          while (true) {
            if (!(::BareRuby::Integer::less(::BareRuby::aot::total_6(self_66, (head_67 = (arg_69 = i_68, arg_70 = \
        head_67, ::BareRuby::aot::new_2(&region_71, arg_69, arg_70)))), 40))) {
              ::BareRuby::moving::leave({region_73, &region_71}, head_67);
              if (region_73.small()) region_73.start = __builtin_alloca(region_73.grow());
              ::BareRuby::moving::receive(region_73, head_67);
              ::BareRuby::moving::forget(&region_71);
              break;
            }
            head_67 = ::BareRuby::aot::new_2(&region_72, 1, head_67);
            i_68 = ::BareRuby::Integer::plus(i_68, 1);
            ::BareRuby::moving::leave({region_73, &region_71, &region_72}, head_67);
            if (region_73.small()) region_73.start = __builtin_alloca(region_73.grow());
            ::BareRuby::moving::receive(region_73, head_67);
            ::BareRuby::moving::forget(&region_71);
            ::BareRuby::moving::forget(&region_72);
          }
          return ::BareRuby::aot::total_6(self_66, head_67);
        }
        int32_t nested_11(::BareRuby::aot::Object* self_75) {
          ::BareRuby::moving::Room region_89{};
          ::BareRuby::moving::Room region_92{};
          ::BareRuby::aot::Node_1* rows_76{};
          int32_t i_77{};
          ::BareRuby::aot::Node_1* row_78{};
          int32_t j_79{};
          ::BareRuby::aot::Node_1 region_80{};
          ::BareRuby::aot::Node_1 region_81{};
          ::BareRuby::aot::Node_1 region_82{};
          int32_t arg_83{};
          ::BareRuby::aot::Node_1* arg_84{};
          int32_t arg_85{};
          int32_t arg_86{};
          int32_t arg_87{};
          ::BareRuby::aot::Node_1* arg_88{};
          int32_t arg_90{};
          ::BareRuby::aot::Node_1* arg_91{};
          ::BareRuby::moving::Frame frame_93{{&region_80, &region_81, &region_82}, {&region_89, &region_92}};
          rows_76 = nullptr;
          i_77 = 0;
          while (::BareRuby::Integer::less(i_77, 3)) {
            row_78 = nullptr;
            j_79 = 0;
            while (::BareRuby::Integer::less(j_79, 3)) {
              row_78 = (arg_83 = j_79, arg_84 = row_78, ::BareRuby::aot::new_2(&region_81, arg_83, arg_84));
              if ((arg_85 = j_79, arg_86 = i_77, ::BareRuby::Integer::same(arg_85, arg_86))) {
                rows_76 = (arg_87 = i_77, arg_88 = rows_76, ::BareRuby::aot::new_2(&region_82, arg_87, arg_88));
              }
              j_79 = ::BareRuby::Integer::plus(j_79, 1);
              ::BareRuby::moving::leave({region_89, &region_81, &region_82}, row_78, rows_76);
              if (region_89.small()) region_89.start = __builtin_alloca(region_89.grow());
              ::BareRuby::moving::receive(region_89, row_78, rows_76);
              ::BareRuby::moving::forget(&region_81);
              ::BareRuby::moving::forget(&region_82);
            }
            rows_76 = (arg_90 = ::BareRuby::aot::total_6(self_75, row_78), arg_91 = rows_76, \
        ::BareRuby::aot::new_2(&region_80, arg_90, arg_91));
            i_77 = ::BareRuby::Integer::plus(i_77, 1);
            ::BareRuby::moving::leave({region_92, &region_80, region_89}, rows_76);
            if (region_92.small()) region_92.start = __builtin_alloca(region_92.grow());
            ::BareRuby::moving::receive(region_92, rows_76);
            ::BareRuby::moving::forget(&region_80);
          }
          return ::BareRuby::aot::total_6(self_75, rows_76);
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
        void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_99{};
            ::BareRuby::moving::Room region_104{};
            ::BareRuby::aot::Object* self_94{&main_object};
            int32_t arg_95{};
            ::BareRuby::aot::Node_1* arg_96{};
            ::BareRuby::aot::Node_1 region_97{};
            ::BareRuby::aot::Node_1* received_98{};
            int32_t arg_100{};
            ::BareRuby::aot::Node_1* arg_101{};
            ::BareRuby::aot::Node_1 region_102{};
            ::BareRuby::aot::Node_1* received_103{};
            ::BareRuby::Object::show(::BareRuby::aot::skipped_7(self_94));
            ::BareRuby::Object::show(::BareRuby::aot::broken_8(self_94));
            received_98 = ::BareRuby::aot::returned_9(self_94, &region_97, 2);
            if (region_99.small()) region_99.start = __builtin_alloca(region_99.grow());
            ::BareRuby::moving::receive(region_99, received_98);
            arg_96 = received_98;
            arg_95 = ::BareRuby::aot::total_6(self_94, arg_96);
            ::BareRuby::Object::show(arg_95);
            received_103 = ::BareRuby::aot::returned_9(self_94, &region_102, 7);
            if (region_104.small()) region_104.start = __builtin_alloca(region_104.grow());
            ::BareRuby::moving::receive(region_104, received_103);
            arg_101 = received_103;
            arg_100 = ::BareRuby::aot::total_6(self_94, arg_101);
            ::BareRuby::Object::show(arg_100);
            ::BareRuby::Object::show(::BareRuby::aot::tested_10(self_94));
            ::BareRuby::Object::show(::BareRuby::aot::nested_11(self_94));
          }
        }
      CPP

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

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq(expected_output) }
    end

    context "with exceptions that a global variable keeps after the program handles them" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize = nil
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NoMethodError < StandardError
          attr_reader :code
          def initialize
            @code = 5
            $failed = self
          end
        end
        class KeepError < StandardError
          attr_reader :code
          def initialize
            @code = 3 unless $kept
            $kept = self
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          def next = self + 1
        end
        def maybe(flag) = flag ? 3 : nil
        def handle
          Primitive.raise_exception(KeepError)
        rescue KeepError
          0
        end
        def count(flag)
          show(maybe(flag).next)
        rescue NoMethodError
          0
        end
        i = 0
        while i < 3
          handle
          kept = $kept
          show(kept ? kept.code || 0 : 1)
          i += 1
        end
        count(true)
        count(false)
        handle
        failed = $failed
        show(failed.code || 0) if failed
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct KeepError_1;
        struct NoMethodError_2;
        struct Object {};
        struct KeepError_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        struct NoMethodError_2 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        ::BareRuby::aot::NoMethodError_2* failed_12{};
        ::BareRuby::aot::KeepError_1* kept_13{};
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2*);
        ::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1*);
        ::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1*);
        int32_t next_8(int32_t);
        ::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object*, bool);
        int32_t handle_10(::BareRuby::aot::Object*, ::BareRuby::aot::KeepError_1*);
        ::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_2*, bool);
        [[noreturn]] void fail_NoMethodError_3(::BareRuby::aot::NoMethodError_2* region_14) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_14 = ::BareRuby::aot::NoMethodError_2{};
          ::BareRuby::aot::initialize_5(region_14);
          throw region_14;
        }
        ::BareRuby::Nilable<int32_t> code_4(::BareRuby::aot::NoMethodError_2* self_15) {
          return self_15->code;
        }
        ::BareRuby::aot::NoMethodError_2* initialize_5(::BareRuby::aot::NoMethodError_2* self_16) {
          self_16->code = ::BareRuby::Nilable<int32_t>{true, 5};
          return (failed_12 = self_16);
        }
        ::BareRuby::Nilable<int32_t> code_6(::BareRuby::aot::KeepError_1* self_17) {
          return self_17->code;
        }
        ::BareRuby::aot::KeepError_1* initialize_7(::BareRuby::aot::KeepError_1* self_18) {
          if (kept_13 != nullptr) {
          } else {
            self_18->code = ::BareRuby::Nilable<int32_t>{true, 3};
          }
          return (kept_13 = self_18);
        }
        int32_t next_8(int32_t self_19) {
          return ::BareRuby::Integer::plus(self_19, 1);
        }
        ::BareRuby::Nilable<int32_t> maybe_9(::BareRuby::aot::Object* self_20, bool flag_21) {
          if (flag_21) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        int32_t handle_10(::BareRuby::aot::Object* self_22, ::BareRuby::aot::KeepError_1* region_23) {
          int32_t value_26{};
          {
            const std::size_t top_27 = ::BareRuby::exception_top;
            try {
              if (::BareRuby::handled != nullptr) std::terminate();
              *region_23 = ::BareRuby::aot::KeepError_1{};
              ::BareRuby::aot::initialize_7(region_23);
              throw region_23;
            } catch (::BareRuby::aot::KeepError_1* exception_24) {
              ::BareRuby::Handling handling_25{exception_24};
              value_26 = 0;
              ::BareRuby::exception_top = top_27;
              return value_26;
            }
          }
        }
        ::BareRuby::Nilable<int32_t> count_11(::BareRuby::aot::Object* self_28, ::BareRuby::aot::NoMethodError_2* \
        region_29, bool flag_30) {
          ::BareRuby::Nilable<int32_t> arg_31{};
          ::BareRuby::Nilable<int32_t> value_34{};
          {
            const std::size_t top_35 = ::BareRuby::exception_top;
            try {
              return (::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_9(self_28, flag_30), (arg_31.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(region_29)), \
        ::BareRuby::aot::next_8(arg_31.value))), ::BareRuby::Nilable<int32_t>{});
            } catch (::BareRuby::aot::NoMethodError_2* exception_32) {
              ::BareRuby::Handling handling_33{exception_32};
              value_34 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::exception_top = top_35;
              return value_34;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::KeepError_1 region_36{};
          ::BareRuby::aot::KeepError_1 region_37{};
          ::BareRuby::aot::NoMethodError_2 region_38{};
          ::BareRuby::aot::NoMethodError_2 region_39{};
          ::BareRuby::aot::NoMethodError_2 region_40{};
          ::BareRuby::aot::NoMethodError_2 region_41{};
          ::BareRuby::aot::KeepError_1 region_42{};
          ::BareRuby::aot::NoMethodError_2 region_43{};
          try {
            {
              ::BareRuby::aot::Object* self_44{&main_object};
              int32_t i_45{};
              ::BareRuby::aot::KeepError_1* kept_46{};
              ::BareRuby::aot::NoMethodError_2* failed_47{};
              std::size_t choice_48{};
              ::BareRuby::aot::KeepError_1* arg_49{};
              ::BareRuby::Nilable<int32_t> left_50{};
              ::BareRuby::aot::NoMethodError_2* arg_51{};
              ::BareRuby::Nilable<int32_t> left_52{};
              i_45 = 0;
              while (::BareRuby::Integer::less(i_45, 3)) {
                choice_48 = ::BareRuby::moving::unused({{&region_36}, {&region_37}}, {::BareRuby::aot::kept_13});
                ::BareRuby::aot::handle_10(self_44, ::BareRuby::moving::chosen({&region_36, &region_37}, choice_48));
                kept_46 = ::BareRuby::aot::kept_13;
                ::BareRuby::Object::show((kept_46 != nullptr ? ((left_50 = (arg_49 = kept_46, (arg_49 != nullptr ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_3(::BareRuby::moving::chosen({&region_38, \
        &region_39}, ::BareRuby::moving::unused({{&region_38}, {&region_39}}, {::BareRuby::aot::failed_12})))), \
        ::BareRuby::aot::code_6(arg_49))).present ? left_50.value : 0) : 1));
                i_45 = ::BareRuby::Integer::plus(i_45, 1);
              }
              ::BareRuby::aot::count_11(self_44, &region_40, true);
              ::BareRuby::aot::count_11(self_44, &region_41, false);
              ::BareRuby::aot::handle_10(self_44, &region_42);
              failed_47 = ::BareRuby::aot::failed_12;
              if (failed_47 != nullptr) {
                ::BareRuby::Object::show(((left_52 = (arg_51 = failed_47, (arg_51 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3(&region_43)), ::BareRuby::aot::code_4(arg_51))).present ? left_52.value \
        : 0));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("3\n0\n0\n4\n5\n") }
    end

    context "with interpolated values whose to_s stores the objects that a recursive method creates" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
          Primitive.native_def :print, function: :print, returns: nil, parameters: { value: Int }
        end
        class String
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class Integer
          Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Link
          attr_reader :value, :older
          def initialize(value, older)
            @value = value
            @older = older
          end
        end
        class Tag
          def initialize(count) = @count = count
          def add(count)
            return nil if count == 0
            $links = Link.new(count, $links)
            add(count - 1)
          end
          def to_s
            add(@count)
            "tag"
          end
        end
        $links = nil
        show("#{Tag.new(3)} #{Tag.new(2)}")
        link = $links
        while link
          print(link.value)
          link = link.older
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include <exception>
        #include "nilable.hpp"
        #include "string.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        const ::BareRuby::String string_39{"tag", 3};
        const ::BareRuby::String string_49{" ", 1};
        }

        namespace BareRuby::aot {
        struct Tag_1;
        struct Link_2;
        struct Object {};
        struct Tag_1 {
          ::BareRuby::Nilable<int32_t> count{};
        };
        struct Link_2 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Link_2* older{};
        };
        ::BareRuby::aot::Link_2* links_11{};
        void visit_references(Link_2& object) {
          ::BareRuby::moving::visit(object.older);
        }
        struct Storages_12 : ::BareRuby::moving::Movable {} storages_12{};
        void visit_references(Storages_12&) {
          ::BareRuby::moving::visit(links_11);
        }
        ::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1*, int32_t);
        ::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, \
        ::BareRuby::aot::Link_2*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2*);
        ::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2*);
        ::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2*, ::BareRuby::Nilable<int32_t>, \
        ::BareRuby::aot::Link_2*);
        int32_t initialize_8(::BareRuby::aot::Tag_1*, int32_t);
        void add_9(::BareRuby::aot::Tag_1*, ::BareRuby::Nilable<int32_t>);
        ::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1*);
        ::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1* region_13, int32_t forwarded_14) {
          *region_13 = ::BareRuby::aot::Tag_1{};
          ::BareRuby::aot::initialize_8(region_13, forwarded_14);
          return region_13;
        }
        ::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2* region_15, ::BareRuby::Nilable<int32_t> forwarded_16, \
        ::BareRuby::aot::Link_2* forwarded_17) {
          ::BareRuby::Nilable<int32_t> arg_18{};
          ::BareRuby::aot::Link_2* arg_19{};
          arg_18 = forwarded_16;
          arg_19 = forwarded_17;
          *region_15 = ::BareRuby::aot::Link_2{};
          ::BareRuby::aot::initialize_7(region_15, arg_18, arg_19);
          return region_15;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Link_2* self_20) {
          return self_20->value;
        }
        ::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2* self_21) {
          return self_21->older;
        }
        ::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2* self_22, ::BareRuby::Nilable<int32_t> value_23, \
        ::BareRuby::aot::Link_2* older_24) {
          self_22->value = value_23;
          return ((::BareRuby::moving::hold(self_22), self_22->older = older_24));
        }
        int32_t initialize_8(::BareRuby::aot::Tag_1* self_25, int32_t count_26) {
          return (self_25->count = ::BareRuby::Nilable<int32_t>{true, count_26}).value;
        }
        void add_9(::BareRuby::aot::Tag_1* self_27, ::BareRuby::Nilable<int32_t> count_28) {
          ::BareRuby::moving::Room region_31{};
          ::BareRuby::aot::Link_2 region_29{};
          ::BareRuby::Nilable<int32_t> arg_30{};
          ::BareRuby::Nilable<int32_t> arg_32{};
          ::BareRuby::aot::Link_2* arg_33{};
          ::BareRuby::Nilable<int32_t> arg_34{};
          ::BareRuby::moving::Frame frame_35{{&region_29}, {&region_31}};
          if ((arg_30 = count_28, (arg_30.present ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::Integer::same(arg_30.value, 0))) {
            ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
            return;
          }
          links_11 = (arg_32 = count_28, arg_33 = links_11, ::BareRuby::aot::new_4(&region_29, arg_32, arg_33));
          ::BareRuby::aot::add_9(self_27, ::BareRuby::Nilable<int32_t>{true, (arg_34 = count_28, (arg_34.present ? \
        static_cast<void>(0) : std::terminate()), ::BareRuby::Integer::minus(arg_34.value, 1))});
          if (region_31.small()) region_31.start = __builtin_alloca(region_31.grow());
          ::BareRuby::moving::receive(region_31);
          ::BareRuby::moving::leave({&region_29, region_31}, &::BareRuby::aot::storages_12);
          return;
        }
        ::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1* self_36) {
          ::BareRuby::moving::Room region_38{};
          ::BareRuby::String* value_37{};
          ::BareRuby::moving::Frame frame_40{{}, {&region_38}};
          ::BareRuby::aot::add_9(self_36, self_36->count);
          if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
          ::BareRuby::moving::receive(region_38);
          value_37 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_39);
          ::BareRuby::moving::leave({region_38}, &::BareRuby::aot::storages_12);
          return value_37;
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Link_2>(); }
        void detach_holders() { detach<::BareRuby::aot::Link_2>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          {
            ::BareRuby::moving::Room region_48{};
            ::BareRuby::moving::Room region_53{};
            ::BareRuby::aot::Object* self_41{&main_object};
            ::BareRuby::aot::Link_2* link_42{};
            ::BareRuby::String* arg_44{};
            ::BareRuby::aot::Tag_1* value_45{};
            ::BareRuby::aot::Tag_1 region_46{};
            ::BareRuby::String* text_47{};
            ::BareRuby::aot::Tag_1* value_50{};
            ::BareRuby::aot::Tag_1 region_51{};
            ::BareRuby::String* text_52{};
            std::array<const ::BareRuby::String*, 3> parts_54{};
            void* bytes_55{};
            ::BareRuby::aot::Link_2* arg_56{};
            ::BareRuby::Nilable<int32_t> arg_57{};
            ::BareRuby::aot::Link_2* arg_58{};
            ::BareRuby::String region_43{};
            ::BareRuby::aot::links_11 = nullptr;
            value_45 = ::BareRuby::aot::new_3(&region_46, 3);
            text_47 = ::BareRuby::aot::to_s_10(value_45);
            if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
            ::BareRuby::moving::receive(region_48);
            value_50 = ::BareRuby::aot::new_3(&region_51, 2);
            text_52 = ::BareRuby::aot::to_s_10(value_50);
            if (region_53.small()) region_53.start = __builtin_alloca(region_53.grow());
            ::BareRuby::moving::receive(region_53);
            parts_54 = {text_47, &::BareRuby::aot::string_49, text_52};
            bytes_55 = __builtin_alloca(::BareRuby::joined_length(parts_54));
            region_43 = ::BareRuby::join(parts_54, bytes_55);
            arg_44 = &region_43;
            ::BareRuby::Object::show(arg_44);
            link_42 = ::BareRuby::aot::links_11;
            while (link_42 != nullptr) {
              (arg_57 = (arg_56 = link_42, (arg_56 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::value_5(arg_56)), (arg_57.present ? \
        static_cast<void>(::BareRuby::Object::print(arg_57.value)) : std::terminate()));
              link_42 = (arg_58 = link_42, (arg_58 != nullptr ? static_cast<void>(0) : std::terminate()), \
        ::BareRuby::aot::older_6(arg_58));
            }
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(BareRuby::String* text) { std::printf("%.*s\\n", text->length, text->bytes); }
        void BareRuby::Object::print(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::minus(int32_t value, int32_t other) { return value - other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("tag tag\n1\n2\n1\n2\n3\n") }
    end

    context "with a loop whose operations raise exceptions that a global variable keeps" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NoMethodError < StandardError
          attr_reader :code
          def initialize
            $count = $count + 1
            @code = $count
            $kept = self unless $count == 2
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        def maybe(flag) = flag ? 3 : nil
        $count = 0
        $kept = nil
        i = 0
        while i < 4
          begin
            show(maybe(i == 0) + 1)
          rescue NoMethodError
            kept = $kept
            show(kept ? kept.code || 0 : 0)
          end
          i += 1
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct Object {};
        struct NoMethodError_1 {
          ::BareRuby::Nilable<int32_t> code{};
        };
        ::BareRuby::Nilable<int32_t> count_6{};
        ::BareRuby::aot::NoMethodError_1* kept_7{};
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1*, \
        ::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object*, bool);
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_8) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_8 = ::BareRuby::aot::NoMethodError_1{};
          ::BareRuby::aot::initialize_4(region_8, region_8);
          throw region_8;
        }
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_9) {
          return self_9->code;
        }
        ::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1* self_10, \
        ::BareRuby::aot::NoMethodError_1* region_11) {
          ::BareRuby::Nilable<int32_t> arg_12{};
          ::BareRuby::Nilable<int32_t> arg_13{};
          count_6 = ::BareRuby::Nilable<int32_t>{true, (arg_12 = count_6, (arg_12.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::plus(arg_12.value, 1))};
          self_10->code = count_6;
          if ((arg_13 = count_6, (arg_13.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::same(arg_13.value, 2))) {
            return nullptr;
          } else {
            return (kept_7 = self_10);
          }
        }
        ::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object* self_14, bool flag_15) {
          if (flag_15) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::NoMethodError_1 region_16{};
          ::BareRuby::aot::NoMethodError_1 region_17{};
          ::BareRuby::aot::NoMethodError_1 region_18{};
          ::BareRuby::aot::NoMethodError_1 region_19{};
          ::BareRuby::aot::NoMethodError_1 region_20{};
          try {
            {
              ::BareRuby::aot::Object* self_21{&main_object};
              int32_t i_22{};
              ::BareRuby::Nilable<int32_t> arg_23{};
              ::BareRuby::aot::NoMethodError_1* arg_27{};
              ::BareRuby::Nilable<int32_t> left_28{};
              ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::aot::kept_7 = nullptr;
              i_22 = 0;
              while (::BareRuby::Integer::less(i_22, 4)) {
                {
                  const std::size_t top_29 = ::BareRuby::exception_top;
                  try {
                    ::BareRuby::Object::show((arg_23 = ::BareRuby::aot::maybe_5(self_21, \
        ::BareRuby::Integer::same(i_22, 0)), (arg_23.present ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(::BareRuby::moving::chosen({&region_16, &region_17}, \
        ::BareRuby::moving::unused({{&region_16}, {&region_17}}, {::BareRuby::aot::kept_7})))), \
        ::BareRuby::Integer::plus(arg_23.value, 1)));
                  } catch (::BareRuby::aot::NoMethodError_1* exception_24) {
                    ::BareRuby::Handling handling_25{exception_24};
                    ::BareRuby::aot::NoMethodError_1* kept_26{};
                    kept_26 = ::BareRuby::aot::kept_7;
                    ::BareRuby::Object::show((kept_26 != nullptr ? ((left_28 = (arg_27 = kept_26, (arg_27 != nullptr ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(::BareRuby::moving::chosen({&region_18, \
        &region_19, &region_20}, ::BareRuby::moving::unused({{&region_18}, {&region_19}, {&region_20}}, {kept_26, \
        ::BareRuby::aot::kept_7})))), ::BareRuby::aot::code_3(arg_27))).present ? left_28.value : 0) : 0));
                    ::BareRuby::exception_top = top_29;
                  }
                }
                i_22 = ::BareRuby::Integer::plus(i_22, 1);
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n1\n3\n") }
    end

    context "with a loop that reads the exceptions that a global variable keeps and may raise another one" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NoMethodError < StandardError
          attr_reader :code, :older
          def initialize
            @code = $kept ? 5 : 3
            @older = $kept
            $kept = self
          end
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
        end
        def maybe(flag) = flag ? 3 : nil
        def try
          show(maybe(false) + 1)
        rescue NoMethodError
          0
        end
        show(maybe(true) + 1)
        $kept = nil
        try
        begin
          show(maybe(false) + 1)
        rescue NoMethodError
          show(1)
        end
        kept = $kept
        while kept
          show(kept.code || 0)
          kept = kept.older
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct NoMethodError_1;
        struct Object {};
        struct NoMethodError_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> code{};
          ::BareRuby::aot::NoMethodError_1* older{};
        };
        ::BareRuby::aot::NoMethodError_1* kept_8{};
        void visit_references(NoMethodError_1& object) {
          ::BareRuby::moving::visit(object.older);
        }
        struct Storages_9 : ::BareRuby::moving::Movable {} storages_9{};
        void visit_references(Storages_9&) {
          ::BareRuby::moving::visit(kept_8);
        }
        void visit_raised_10() {
          try {
            throw;
          } catch (::BareRuby::aot::NoMethodError_1* exception) {
            ::BareRuby::moving::visit_exception(exception);
          } catch (...) {}
        }
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1*);
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object*, bool);
        ::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_1*);
        [[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_11) {
          if (::BareRuby::handled != nullptr) std::terminate();
          *region_11 = ::BareRuby::aot::NoMethodError_1{};
          ::BareRuby::aot::initialize_5(region_11);
          throw region_11;
        }
        ::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_12) {
          return self_12->code;
        }
        ::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1* self_13) {
          return self_13->older;
        }
        ::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1* self_14) {
          if (kept_8 != nullptr) {
            self_14->code = ::BareRuby::Nilable<int32_t>{true, 5};
          } else {
            self_14->code = ::BareRuby::Nilable<int32_t>{true, 3};
          }
          self_14->older = kept_8;
          return (kept_8 = self_14);
        }
        ::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_15, bool flag_16) {
          if (flag_16) {
            return ::BareRuby::Nilable<int32_t>{true, 3};
          } else {
            return ::BareRuby::Nilable<int32_t>{};
          }
        }
        ::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object* self_17, ::BareRuby::aot::NoMethodError_1* \
        region_18) {
          ::BareRuby::Nilable<int32_t> arg_19{};
          ::BareRuby::Nilable<int32_t> value_23{};
          {
            const std::size_t top_24 = ::BareRuby::exception_top;
            try {
              return (::BareRuby::Object::show((arg_19 = ::BareRuby::aot::maybe_6(self_17, false), (arg_19.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_18)), \
        ::BareRuby::Integer::plus(arg_19.value, 1))), ::BareRuby::Nilable<int32_t>{});
            } catch (::BareRuby::aot::NoMethodError_1* raised_22) {
              ::BareRuby::aot::NoMethodError_1* exception_20 = ::BareRuby::moved_exception(raised_22);
              ::BareRuby::Handling handling_21{exception_20};
              value_23 = ::BareRuby::Nilable<int32_t>{true, 0};
              ::BareRuby::exception_top = top_24;
              return value_23;
            }
          }
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          ::BareRuby::aot::NoMethodError_1 region_25{};
          ::BareRuby::aot::NoMethodError_1 region_26{};
          ::BareRuby::aot::NoMethodError_1 region_27{};
          try {
            {
              ::BareRuby::moving::Room region_42{};
              ::BareRuby::aot::Object* self_28{&main_object};
              ::BareRuby::aot::NoMethodError_1* kept_29{};
              ::BareRuby::Nilable<int32_t> arg_30{};
              ::BareRuby::Nilable<int32_t> arg_31{};
              ::BareRuby::aot::NoMethodError_1* arg_38{};
              ::BareRuby::Nilable<int32_t> left_39{};
              ::BareRuby::aot::NoMethodError_1* arg_40{};
              ::BareRuby::Object::show((arg_30 = ::BareRuby::aot::maybe_6(self_28, true), (arg_30.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_25)), \
        ::BareRuby::Integer::plus(arg_30.value, 1)));
              ::BareRuby::aot::kept_8 = nullptr;
              ::BareRuby::aot::try_7(self_28, &region_26);
              {
                const std::size_t top_35 = ::BareRuby::exception_top;
                try {
                  ::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_6(self_28, false), (arg_31.present ? \
        static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_27)), \
        ::BareRuby::Integer::plus(arg_31.value, 1)));
                } catch (::BareRuby::aot::NoMethodError_1* raised_34) {
                  ::BareRuby::aot::NoMethodError_1* exception_32 = ::BareRuby::moved_exception(raised_34);
                  ::BareRuby::Handling handling_33{exception_32};
                  ::BareRuby::Object::show(1);
                  ::BareRuby::exception_top = top_35;
                }
              }
              kept_29 = ::BareRuby::aot::kept_8;
              const std::size_t top_41 = ::BareRuby::exception_top;
              while (kept_29 != nullptr) {
                try {
                  ::BareRuby::aot::NoMethodError_1* region_36 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
                  ::BareRuby::aot::NoMethodError_1* region_37 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
                  ::BareRuby::Object::show(((left_39 = (arg_38 = kept_29, (arg_38 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_36)), ::BareRuby::aot::code_3(arg_38))).present ? left_39.value : \
        0));
                  kept_29 = (arg_40 = kept_29, (arg_40 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_2(region_37)), ::BareRuby::aot::older_4(arg_40));
                  ::BareRuby::moving::leave({region_42, ::BareRuby::moving::raised_after(top_41)}, \
        &::BareRuby::aot::storages_9, kept_29);
                  ::BareRuby::exception_top = top_41;
                  if (region_42.small()) region_42.start = __builtin_alloca(region_42.grow());
                  ::BareRuby::moving::receive(region_42, &::BareRuby::aot::storages_9, kept_29);
                } catch (...) {
                  ::BareRuby::moving::leave({region_42, ::BareRuby::moving::raised_after(top_41)}, \
        &::BareRuby::aot::storages_9, kept_29, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_10});
                  if (region_42.small()) region_42.start = __builtin_alloca(region_42.grow());
                  ::BareRuby::moving::receive(region_42, &::BareRuby::aot::storages_9, kept_29, \
        ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_10});
                  throw;
                }
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("4\n1\n5\n3\n") }
    end

    context "with jumps that go through ensure clauses in a loop that keeps the objects it creates" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NoMethodError
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :value
          attr_reader :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        list = nil
        index = 0
        while true
          index = index + 1
          begin
            list = Node.new(index, list)
            next if index < 2
            break if index == 4
          ensure
            show(index == 2 || index == 3 ? index + 10 : list.value)
          end
        end
        while list
          show(list.value)
          list = list.rest
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct NoMethodError_2;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Node_1* rest{};
        };
        struct NoMethodError_2 {};
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.rest);
        }
        [[noreturn]] void fail_NoMethodError_3();
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        [[noreturn]] void fail_NoMethodError_3() {
          ::BareRuby::aot::NoMethodError_2* region_8 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          throw region_8;
        }
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1* region_9, int32_t forwarded_10, \
        ::BareRuby::aot::Node_1* forwarded_11) {
          int32_t arg_12{};
          ::BareRuby::aot::Node_1* arg_13{};
          arg_12 = forwarded_10;
          arg_13 = forwarded_11;
          *region_9 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_7(region_9, arg_12, arg_13);
          return region_9;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1* self_14) {
          return self_14->value;
        }
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1* self_15) {
          return self_15->rest;
        }
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1* self_16, int32_t value_17, \
        ::BareRuby::aot::Node_1* rest_18) {
          self_16->value = ::BareRuby::Nilable<int32_t>{true, value_17};
          return (self_16->rest = rest_18);
        }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::moving::Room region_29{};
              ::BareRuby::aot::Object* self_19{&main_object};
              ::BareRuby::aot::Node_1* list_20{};
              int32_t index_21{};
              int32_t arg_23{};
              ::BareRuby::aot::Node_1* arg_24{};
              ::BareRuby::Nilable<int32_t> arg_27{};
              ::BareRuby::Nilable<int32_t> arg_28{};
              ::BareRuby::Nilable<int32_t> arg_30{};
              ::BareRuby::aot::Node_1* arg_31{};
              ::BareRuby::Nilable<int32_t> arg_32{};
              ::BareRuby::aot::Node_1* arg_33{};
              list_20 = nullptr;
              index_21 = 0;
              while (true) {
                ::BareRuby::aot::Node_1 region_22{};
                index_21 = ::BareRuby::Integer::plus(index_21, 1);
                {
                  {
                    list_20 = (arg_23 = index_21, arg_24 = list_20, ::BareRuby::aot::new_4(&region_22, arg_23, arg_24));
                    if (::BareRuby::Integer::less(index_21, 2)) {
                      goto leave_25;
                    }
                    if (::BareRuby::Integer::same(index_21, 4)) {
                      goto leave_26;
                    }
                  }
                  {
                    (arg_27 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_27.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_27.value)) : std::terminate()));
                  }
                  goto end_1;
                  leave_25: {
                    (arg_28 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_28.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_28.value)) : std::terminate()));
                    ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                    if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                    ::BareRuby::moving::receive(region_29, list_20);
                    continue;
                  }
                  leave_26: {
                    (arg_30 = ((::BareRuby::Integer::same(index_21, 2) ? true : ::BareRuby::Integer::same(index_21, \
        3)) ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::plus(index_21, 10)} : \
        ::BareRuby::aot::value_5(list_20)), (arg_30.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_30.value)) : std::terminate()));
                    ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                    if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                    ::BareRuby::moving::receive(region_29, list_20);
                    break;
                  }
                  end_1:;
                }
                ::BareRuby::moving::leave({region_29, &region_22}, list_20);
                if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
                ::BareRuby::moving::receive(region_29, list_20);
              }
              while (list_20 != nullptr) {
                (arg_32 = (arg_31 = list_20, (arg_31 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::value_5(arg_31)), (arg_32.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_32.value)) : std::terminate()));
                list_20 = (arg_33 = list_20, (arg_33 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::rest_6(arg_33));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("1\n12\n13\n4\n4\n3\n2\n1\n") }
    end

    context "with a recursive method that returns the objects it creates through an ensure clause" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
          Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
        end
        class Class
          def new(...) = Primitive.new_instance(...)
        end
        class NoMethodError
        end
        class Integer
          Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
          Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
        end
        class Node
          attr_reader :value
          attr_reader :rest
          def initialize(value, rest)
            @value = value
            @rest = rest
          end
        end
        def build(count)
          begin
            return nil if count < 1
            return Node.new(count, build(count + -1))
          ensure
            show(count + 10)
          end
        end
        list = build(3)
        while list
          show(list.value)
          list = list.rest
        end
      RUBY

      let(:expected_text) { <<~CPP }
        #include <cstdint>
        #include "nilable.hpp"
        #include "exception.hpp"
        #include "moving.hpp"
        #include "main.native.hpp"

        namespace BareRuby::aot {
        struct Node_1;
        struct NoMethodError_2;
        struct Object {};
        struct Node_1 : ::BareRuby::moving::Movable {
          ::BareRuby::Nilable<int32_t> value{};
          ::BareRuby::aot::Node_1* rest{};
        };
        struct NoMethodError_2 {};
        void visit_references(Node_1& object) {
          ::BareRuby::moving::visit(object.rest);
        }
        [[noreturn]] void fail_NoMethodError_3();
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
        ::BareRuby::aot::Node_1* build_8(::BareRuby::aot::Object*, int32_t);
        [[noreturn]] void fail_NoMethodError_3() {
          ::BareRuby::aot::NoMethodError_2* region_9 = \
        ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
          if (::BareRuby::handled != nullptr) std::terminate();
          throw region_9;
        }
        ::BareRuby::aot::Node_1* new_4(::BareRuby::aot::Node_1* region_10, int32_t forwarded_11, \
        ::BareRuby::aot::Node_1* forwarded_12) {
          int32_t arg_13{};
          ::BareRuby::aot::Node_1* arg_14{};
          arg_13 = forwarded_11;
          arg_14 = forwarded_12;
          *region_10 = ::BareRuby::aot::Node_1{};
          ::BareRuby::aot::initialize_7(region_10, arg_13, arg_14);
          return region_10;
        }
        ::BareRuby::Nilable<int32_t> value_5(::BareRuby::aot::Node_1* self_15) {
          return self_15->value;
        }
        ::BareRuby::aot::Node_1* rest_6(::BareRuby::aot::Node_1* self_16) {
          return self_16->rest;
        }
        ::BareRuby::aot::Node_1* initialize_7(::BareRuby::aot::Node_1* self_17, int32_t value_18, \
        ::BareRuby::aot::Node_1* rest_19) {
          self_17->value = ::BareRuby::Nilable<int32_t>{true, value_18};
          return ((::BareRuby::moving::hold(self_17), self_17->rest = rest_19));
        }
        ::BareRuby::aot::Node_1* build_8(::BareRuby::aot::Object* self_20, int32_t count_21) {
          ::BareRuby::moving::Room region_29{};
          ::BareRuby::aot::Node_1 region_22{};
          ::BareRuby::aot::Node_1* value_23{};
          ::BareRuby::aot::Node_1* value_25{};
          int32_t arg_26{};
          ::BareRuby::aot::Node_1* arg_27{};
          ::BareRuby::aot::Node_1* received_28{};
          ::BareRuby::moving::Frame frame_31{{&region_22}, {&region_29}};
          {
            {
              if (::BareRuby::Integer::less(count_21, 1)) {
                value_23 = nullptr;
                goto leave_24;
              }
              arg_26 = count_21;
              received_28 = ::BareRuby::aot::build_8(self_20, ::BareRuby::Integer::plus(count_21, -1));
              if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
              ::BareRuby::moving::receive(region_29, received_28);
              arg_27 = received_28;
              value_25 = ::BareRuby::aot::new_4(&region_22, arg_26, arg_27);
              goto leave_30;
            }
            leave_24: {
              ::BareRuby::Object::show(::BareRuby::Integer::plus(count_21, 10));
              ::BareRuby::moving::leave({&region_22, region_29}, value_23);
              return value_23;
            }
            leave_30: {
              ::BareRuby::Object::show(::BareRuby::Integer::plus(count_21, 10));
              ::BareRuby::moving::leave({&region_22, region_29}, value_25);
              return value_25;
            }
          }
        }
        }
        namespace BareRuby::moving {
        void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
        void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
        }

        int main() {
          ::BareRuby::aot::Object main_object{};
          try {
            {
              ::BareRuby::moving::Room region_35{};
              ::BareRuby::aot::Object* self_32{&main_object};
              ::BareRuby::aot::Node_1* list_33{};
              ::BareRuby::aot::Node_1* received_34{};
              ::BareRuby::aot::Node_1* arg_36{};
              ::BareRuby::Nilable<int32_t> arg_37{};
              ::BareRuby::aot::Node_1* arg_38{};
              received_34 = ::BareRuby::aot::build_8(self_32, 3);
              if (region_35.small()) region_35.start = __builtin_alloca(region_35.grow());
              ::BareRuby::moving::receive(region_35, received_34);
              list_33 = received_34;
              while (list_33 != nullptr) {
                (arg_37 = (arg_36 = list_33, (arg_36 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::value_5(arg_36)), (arg_37.present ? \
        static_cast<void>(::BareRuby::Object::show(arg_37.value)) : std::terminate()));
                list_33 = (arg_38 = list_33, (arg_38 != nullptr ? static_cast<void>(0) : \
        ::BareRuby::aot::fail_NoMethodError_3()), ::BareRuby::aot::rest_6(arg_38));
              }
            }
          } catch (...) {
            std::terminate();
          }
        }
      CPP

      let(:native_text) { <<~CPP }
        #include "main.native.hpp"
        #include <cstdio>
        void BareRuby::Object::show(int32_t value) { std::printf("%d\\n", value); }
        int32_t BareRuby::Integer::plus(int32_t value, int32_t other) { return value + other; }
        bool BareRuby::Integer::less(int32_t value, int32_t other) { return value < other; }
        bool BareRuby::Integer::same(int32_t value, int32_t other) { return value == other; }
      CPP

      it { expect(files.fetch("main.cpp")).to eq(expected_text) }
      it { expect(program_output({ **files, "native.cpp" => native_text })).to eq("10\n11\n12\n13\n3\n2\n1\n") }
    end
  end
end

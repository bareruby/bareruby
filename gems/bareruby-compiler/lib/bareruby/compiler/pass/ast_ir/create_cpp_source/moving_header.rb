# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource # rubocop:disable Metrics/ClassLength -- the text of one header is in one place
          # The parts are empty unless the program lists the objects that keep a moved one.
          MOVING_HEADER = <<~CPP
            #pragma once
            #include <cstddef>
            #include <cstdint>
            #include <cstring>
            #include <exception>
            #include <initializer_list>
            #include <type_traits>
            #include <utility>
            #include "exception.hpp"
            %<include>snamespace BareRuby::moving {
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
            inline constexpr bool raising = %<raising>s;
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
            %<blocks>stemplate <typename T>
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
            %<environments>sinline void run_all(Step step) {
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
            %<holders>stemplate <typename... Roots>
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
              %<detaching>s(visit(roots), ...);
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

          # The parts of a program whose moves follow a Proc to its environment. The program knows the type that each
          # number of a literal stands for, so it defines the visit of a Proc.
          MOVING_BLOCKS = {
            include: "#include \"proc.hpp\"\n",
            blocks: "void visit(Proc& block);\n",
            environments: <<~CPP
              template <typename T>
              void visit_environment(Proc& block) {
                T* environment = static_cast<T*>(block.environment);
                visit(environment);
                block.environment = environment;
              }
            CPP
          }.freeze

          # The objects outside the running functions that keep a moved object. The pointer that a move uses links them
          # while nothing moves, so the list takes no other memory.
          MOVING_HOLDERS = {
            holders: <<~CPP,
              void drop_holders();
              void detach_holders();
              // The function that runs now owns the objects in its regions, in its rooms, and in the area of the exceptions
              // above the top where it started. They end with the function, so the list leaves them out.
              struct Owner {
                bool (*owns)(const Owner& owner, const void* object) noexcept;
              };
              inline const Owner* owner = nullptr;
              inline constexpr Owner owner_of_nothing{[](const Owner&, const void*) noexcept { return false; }};
              struct FrameLink {
                const Owner* outer;
                explicit FrameLink(const Owner* running) : outer{std::exchange(owner, running)} {}
                ~FrameLink() {
                  owner = outer;
                  drop_holders();
                }
              };
              template <typename T>
              bool holds(const T* region, const void* object) {
                return Region{region}.contains(object);
              }
              inline bool holds(const Room* room, const void* object) { return Region{*room}.contains(object); }
              inline bool holds(std::size_t top, const void* object) { return raised_after(top).contains(object); }
              template <typename... Parts>
              struct FrameParts {
                bool contains(const void*) const { return false; }
              };
              template <typename Part, typename... Parts>
              struct FrameParts<Part, Parts...> : FrameParts<Parts...> {
                Part part;
                explicit FrameParts(Part first, Parts... rest) : FrameParts<Parts...>{rest...}, part{first} {}
                bool contains(const void* object) const { return holds(part, object) || FrameParts<Parts...>::contains(object); }
              };
              template <typename... Parts>
              struct Frame : Owner, FrameLink, FrameParts<Parts...> {
                explicit Frame(Parts... parts) : Owner{owns_part}, FrameLink{this}, FrameParts<Parts...>{parts...} {}
                static bool owns_part(const Owner& owner, const void* object) noexcept {
                  return static_cast<const Frame&>(owner).contains(object);
                }
              };
              template <>
              struct Frame<> : FrameLink {
                Frame() : FrameLink{&owner_of_nothing} {}
              };
              inline Record last_holder{};
              template <typename T>
              inline T* first_holder = nullptr;
              template <typename T>
              T* hold(T* object) {
                Record*& record = static_cast<Movable&>(*object).record;
                if (owner == nullptr || record != nullptr || owner->owns(*owner, object)) return object;
                record = first_holder<T> != nullptr ? reinterpret_cast<Record*>(first_holder<T>) : &last_holder;
                return first_holder<T> = object;
              }
              template <typename T>
              T* next_holder(T* object) {
                Record* next = std::exchange(static_cast<Movable&>(*object).record, nullptr);
                return next != &last_holder ? reinterpret_cast<T*>(next) : nullptr;
              }
              template <typename T>
              void drop() {
                T* object = std::exchange(first_holder<T>, nullptr);
                while (object != nullptr) hold(std::exchange(object, next_holder(object)));
              }
              template <typename T>
              void hold_again(void* object) {
                hold(static_cast<T*>(object));
              }
              template <typename T>
              void detach() {
                T* object = std::exchange(first_holder<T>, nullptr);
                while (object != nullptr) {
                  T* next = next_holder(object);
                  Record* record = add_record(object);
                  record->hold = hold_again<T>;
                  static_cast<Movable&>(*object).record = record;
                  object = next;
                }
              }
            CPP
            detaching: "detach_holders();\n  "
          }.freeze

          # The bytes of a string move with it, and move alone when the string itself stays. The bytes of a literal are
          # in no region that ends, so nothing writes to a literal, which a chip may keep in its read-only memory.
          MOVABLE_STRING = {
            include: "#include \"moving.hpp\"\n",
            base: " : moving::Movable",
            constructors: <<-CPP,
  String() = default;
  constexpr String(const char* first, int32_t count) : bytes{first}, length{count} {}
            CPP
            functions: <<~CPP
              inline void visit_reference(String*& reference) {
                if (!moving::current.collecting) {
                  if (reference->record != nullptr) reference = static_cast<String*>(reference->record->place);
                } else if (reference->record == nullptr) {
                  const bool moves = reference->length > 0 && moving::leaves(reference->bytes);
                  if (!moves && !moving::leaves(reference)) return;
                  reference->record = moving::add_record(reference);
                  if (!moves) return;
                  moving::append(const_cast<char*>(reference->bytes), reference->length, moving::run_bytes);
                }
              }
              inline void visit_references(String& string) {
                const moving::Record* bytes = string.record->next;
                if (moving::current.collecting || bytes == nullptr || bytes->run != moving::run_bytes) return;
                string.bytes = static_cast<const char*>(bytes->place);
              }
            CPP
          }.freeze

          # An array moves with its elements, which follow it in the new place.
          MOVABLE_ARRAY = {
            include: "#include \"moving.hpp\"\n",
            base: " : moving::Movable",
            record: "{}, ",
            functions: <<~CPP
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
            CPP
          }.freeze
        end
      end
    end
  end
end

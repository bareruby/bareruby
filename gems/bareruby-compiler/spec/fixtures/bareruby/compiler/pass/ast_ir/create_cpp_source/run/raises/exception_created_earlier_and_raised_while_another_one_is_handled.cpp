#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Stop_1;
struct Boom_2;
struct Object {};
struct Stop_1 {};
struct Boom_2 {};
void initialize_3(::BareRuby::aot::Stop_1*);
void initialize_4(::BareRuby::aot::Boom_2*);
::BareRuby::aot::Stop_1* new_5(::BareRuby::aot::Stop_1*);
[[noreturn]] void raise_created_6(::BareRuby::aot::Object*, ::BareRuby::aot::Stop_1*);
void initialize_3(::BareRuby::aot::Stop_1* self_7) {
}
void initialize_4(::BareRuby::aot::Boom_2* self_8) {
}
::BareRuby::aot::Stop_1* new_5(::BareRuby::aot::Stop_1* region_9) {
  *region_9 = ::BareRuby::aot::Stop_1{};
  ::BareRuby::aot::initialize_3(region_9);
  return region_9;
}
[[noreturn]] void raise_created_6(::BareRuby::aot::Object* self_10, ::BareRuby::aot::Stop_1* stop_11) {
  ::BareRuby::aot::Stop_1* exception_12{};
  exception_12 = stop_11;
  if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_12) std::terminate();
  throw exception_12;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::Stop_1 region_13{};
  try {
    {
      ::BareRuby::aot::Object* self_14{&main_object};
      ::BareRuby::aot::Stop_1* stop_15{};
      {
        stop_15 = ::BareRuby::aot::new_5(&region_13);
        {
          try {
            ::BareRuby::aot::Boom_2* region_16 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_4(region_16);
            throw region_16;
          } catch (::BareRuby::aot::Boom_2* exception_17) {
            ::BareRuby::Handling handling_18{exception_17};
            ::BareRuby::Object::show(1);
            ::BareRuby::aot::raise_created_6(self_14, stop_15);
          }
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}

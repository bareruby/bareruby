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
void initialize_3(::BareRuby::aot::Boom_2*);
void initialize_4(::BareRuby::aot::Stop_1*);
[[noreturn]] void stop_5(::BareRuby::aot::Object*);
void initialize_3(::BareRuby::aot::Boom_2* self_6) {
}
void initialize_4(::BareRuby::aot::Stop_1* self_7) {
}
[[noreturn]] void stop_5(::BareRuby::aot::Object* self_8) {
  ::BareRuby::aot::Stop_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_4(region_9);
  throw region_9;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_10{&main_object};
      {
        {
          try {
            ::BareRuby::aot::Boom_2* region_11 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
            if (::BareRuby::handled != nullptr) std::terminate();
            ::BareRuby::aot::initialize_3(region_11);
            throw region_11;
          } catch (::BareRuby::aot::Boom_2* exception_12) {
            ::BareRuby::Handling handling_13{exception_12};
            ::BareRuby::Object::show(1);
            ::BareRuby::aot::stop_5(self_10);
          }
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}

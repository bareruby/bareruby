#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Object {};
struct Boom_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
int32_t initialize_2(::BareRuby::aot::Boom_1*);
int32_t code_3(::BareRuby::aot::Boom_1*);
[[noreturn]] void failed_4(::BareRuby::aot::Object*);
[[noreturn]] void raised_5(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_6) {
  return (self_6->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_3(::BareRuby::aot::Boom_1* self_7) {
  if (self_7->code.present) {
    return self_7->code.value;
  } else {
    return 0;
  }
}
[[noreturn]] void failed_4(::BareRuby::aot::Object* self_8) {
  ::BareRuby::aot::Boom_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_2(region_9);
  throw region_9;
}
[[noreturn]] void raised_5(::BareRuby::aot::Object* self_10) {
  ::BareRuby::aot::failed_4(self_10);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_11{&main_object};
      int32_t x_12{};
      {
        const std::size_t top_15 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::raised_5(self_11);
        } catch (::BareRuby::aot::Boom_1* e_13) {
          ::BareRuby::Handling handling_14{e_13};
          x_12 = ::BareRuby::aot::code_3(e_13);
          ::BareRuby::exception_top = top_15;
        }
      }
      ::BareRuby::Object::show(x_12);
    }
  } catch (...) {
    std::terminate();
  }
}

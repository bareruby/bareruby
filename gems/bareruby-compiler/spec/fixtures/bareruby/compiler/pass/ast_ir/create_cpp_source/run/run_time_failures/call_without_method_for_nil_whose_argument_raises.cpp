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
int32_t called_3(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_4) {
  return (self_4->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t called_3(::BareRuby::aot::Object* self_5) {
  int32_t value_9{};
  {
    const std::size_t top_10 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Boom_1* region_6 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
      if (::BareRuby::handled != nullptr) std::terminate();
      ::BareRuby::aot::initialize_2(region_6);
      throw region_6;
    } catch (::BareRuby::aot::Boom_1* exception_7) {
      ::BareRuby::Handling handling_8{exception_7};
      value_9 = 3;
      ::BareRuby::exception_top = top_10;
      return value_9;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_11{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::called_3(self_11));
    }
  } catch (...) {
    std::terminate();
  }
}

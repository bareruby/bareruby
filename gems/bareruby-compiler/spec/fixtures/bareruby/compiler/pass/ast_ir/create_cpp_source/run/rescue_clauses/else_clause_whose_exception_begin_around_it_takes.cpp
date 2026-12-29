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
int32_t fail_with_3(::BareRuby::aot::Object*, bool);
int32_t outer_4(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
  return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t fail_with_3(::BareRuby::aot::Object* self_6, bool a_7) {
  if (a_7) {
    ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_2(region_8);
    throw region_8;
  }
  return 2;
}
int32_t outer_4(::BareRuby::aot::Object* self_9) {
  int32_t value_12{};
  int32_t value_16{};
  {
    const std::size_t top_17 = ::BareRuby::exception_top;
    try {
      {
        const std::size_t top_13 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::fail_with_3(self_9, false);
        } catch (::BareRuby::aot::Boom_1* exception_10) {
          ::BareRuby::Handling handling_11{exception_10};
          value_12 = 8;
          ::BareRuby::exception_top = top_13;
          return value_12;
        }
        {
          ::BareRuby::Object::show(1);
          return ::BareRuby::aot::fail_with_3(self_9, true);
        }
      }
    } catch (::BareRuby::aot::Boom_1* exception_14) {
      ::BareRuby::Handling handling_15{exception_14};
      value_16 = 9;
      ::BareRuby::exception_top = top_17;
      return value_16;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_18{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::outer_4(self_18));
    }
  } catch (...) {
    std::terminate();
  }
}

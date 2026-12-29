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
int32_t run_4(::BareRuby::aot::Object*, bool);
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
  return 1;
}
int32_t run_4(::BareRuby::aot::Object* self_9, bool a_10) {
  int32_t x_11{};
  int32_t value_12{};
  x_11 = 0;
  {
    try {
      value_12 = ::BareRuby::aot::fail_with_3(self_9, a_10);
    } catch (::BareRuby::aot::Boom_1* exception_13) {
      ::BareRuby::Handling handling_14{exception_13};
      ::BareRuby::Object::show(x_11);
      throw;
    }
    {
      ::BareRuby::Object::show(x_11);
    }
    x_11 = value_12;
  }
  return x_11;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_15{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::run_4(self_15, false));
      {
        const std::size_t top_18 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::run_4(self_15, true);
        } catch (::BareRuby::aot::Boom_1* exception_16) {
          ::BareRuby::Handling handling_17{exception_16};
          ::BareRuby::Object::show(2);
          ::BareRuby::exception_top = top_18;
        }
      }
      ::BareRuby::Object::show(3);
    }
  } catch (...) {
    std::terminate();
  }
}

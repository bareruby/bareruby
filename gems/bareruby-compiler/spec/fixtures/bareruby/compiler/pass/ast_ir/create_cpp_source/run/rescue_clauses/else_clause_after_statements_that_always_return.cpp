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
int32_t failed_3(::BareRuby::aot::Object*, bool);
int32_t tried_4(::BareRuby::aot::Object*, bool);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
  return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t failed_3(::BareRuby::aot::Object* self_6, bool a_7) {
  if (a_7) {
    ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_2(region_8);
    throw region_8;
  }
  return 3;
}
int32_t tried_4(::BareRuby::aot::Object* self_9, bool a_10) {
  int32_t value_13{};
  {
    const std::size_t top_14 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::aot::failed_3(self_9, a_10);
    } catch (::BareRuby::aot::Boom_1* exception_11) {
      ::BareRuby::Handling handling_12{exception_11};
      value_13 = 4;
      ::BareRuby::exception_top = top_14;
      return value_13;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_15{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::tried_4(self_15, false));
      ::BareRuby::Object::show(::BareRuby::aot::tried_4(self_15, true));
    }
  } catch (...) {
    std::terminate();
  }
}

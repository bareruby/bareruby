#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Stop_2;
struct Object {};
struct Boom_1 {
  int32_t code{};
};
struct Stop_2 {};
void initialize_3(::BareRuby::aot::Stop_2*);
int32_t initialize_4(::BareRuby::aot::Boom_1*);
int32_t code_5(::BareRuby::aot::Boom_1*);
int32_t risky_6(::BareRuby::aot::Object*, bool, bool);
int32_t kind_7(::BareRuby::aot::Object*, bool, bool);
void initialize_3(::BareRuby::aot::Stop_2* self_8) {
}
int32_t initialize_4(::BareRuby::aot::Boom_1* self_9) {
  return (self_9->code = 4);
}
int32_t code_5(::BareRuby::aot::Boom_1* self_10) {
  return self_10->code;
}
int32_t risky_6(::BareRuby::aot::Object* self_11, bool a_12, bool b_13) {
  if (a_12) {
    ::BareRuby::aot::Boom_1* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_4(region_14);
    throw region_14;
  }
  if (b_13) {
    ::BareRuby::aot::Stop_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::Stop_2>();
    if (::BareRuby::handled != nullptr) std::terminate();
    ::BareRuby::aot::initialize_3(region_15);
    throw region_15;
  }
  return 3;
}
int32_t kind_7(::BareRuby::aot::Object* self_16, bool a_17, bool b_18) {
  int32_t value_21{};
  int32_t value_25{};
  {
    const std::size_t top_22 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::aot::risky_6(self_16, a_17, b_18);
    } catch (::BareRuby::aot::Stop_2* exception_19) {
      ::BareRuby::Handling handling_20{exception_19};
      value_21 = 5;
      ::BareRuby::exception_top = top_22;
      return value_21;
    } catch (::BareRuby::aot::Boom_1* e_23) {
      ::BareRuby::Handling handling_24{e_23};
      value_25 = ::BareRuby::aot::code_5(e_23);
      ::BareRuby::exception_top = top_22;
      return value_25;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_26{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_26, false, false));
      ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_26, true, false));
      ::BareRuby::Object::show(::BareRuby::aot::kind_7(self_26, false, true));
    }
  } catch (...) {
    std::terminate();
  }
}

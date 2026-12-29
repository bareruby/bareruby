#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Boom_2;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
};
struct Boom_2 {
  ::BareRuby::aot::Pin_1* pin{};
};
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, int32_t);
int32_t initialize_4(::BareRuby::aot::Pin_1*, int32_t);
int32_t number_5(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* initialize_6(::BareRuby::aot::Boom_2*, ::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* pin_7(::BareRuby::aot::Boom_2*);
[[noreturn]] void inner_8(::BareRuby::aot::Object*);
int32_t middle_9(::BareRuby::aot::Object*, bool);
int32_t outer_10(::BareRuby::aot::Object*);
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_11, int32_t forwarded_12) {
  *region_11 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_11, forwarded_12);
  return region_11;
}
int32_t initialize_4(::BareRuby::aot::Pin_1* self_13, int32_t number_14) {
  return (self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14}).value;
}
int32_t number_5(::BareRuby::aot::Pin_1* self_15) {
  if (self_15->number.present) {
    return self_15->number.value;
  } else {
    return 0;
  }
}
::BareRuby::aot::Pin_1* initialize_6(::BareRuby::aot::Boom_2* self_16, ::BareRuby::aot::Pin_1* region_17) {
  return (self_16->pin = ::BareRuby::aot::new_3(region_17, 6));
}
::BareRuby::aot::Pin_1* pin_7(::BareRuby::aot::Boom_2* self_18) {
  return self_18->pin;
}
[[noreturn]] void inner_8(::BareRuby::aot::Object* self_19) {
  ::BareRuby::aot::Boom_2* region_20 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_2>();
  ::BareRuby::aot::Pin_1* region_21 = ::BareRuby::allocate_exception<::BareRuby::aot::Pin_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_6(region_20, region_21);
  throw region_20;
}
int32_t middle_9(::BareRuby::aot::Object* self_22, bool a_23) {
  if (a_23) {
    ::BareRuby::aot::inner_8(self_22);
  }
  return 1;
}
int32_t outer_10(::BareRuby::aot::Object* self_24) {
  int32_t value_28{};
  {
    const std::size_t top_29 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::aot::middle_9(self_24, true);
    } catch (::BareRuby::aot::Boom_2* e_25) {
      ::BareRuby::Handling handling_26{e_25};
      ::BareRuby::aot::Pin_1* pin_27{};
      pin_27 = ::BareRuby::aot::pin_7(e_25);
      if (pin_27 != nullptr) {
        value_28 = ::BareRuby::aot::number_5(pin_27);
      } else {
        value_28 = 0;
      }
      ::BareRuby::exception_top = top_29;
      return value_28;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_30{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::outer_10(self_30));
      ::BareRuby::Object::show(::BareRuby::aot::outer_10(self_30));
    }
  } catch (...) {
    std::terminate();
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
};
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1*);
int32_t initialize_4(::BareRuby::aot::Pin_1*, int32_t);
int32_t number_5();
::BareRuby::Nilable<int32_t> pick_6(::BareRuby::aot::Object*, bool);
::BareRuby::aot::Pin_1* maybe_7(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
bool set_p_8(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_9, int32_t forwarded_10) {
  *region_9 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_9, forwarded_10);
  return region_9;
}
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1* self_11) {
  return self_11->number;
}
int32_t initialize_4(::BareRuby::aot::Pin_1* self_12, int32_t number_13) {
  return (self_12->number = ::BareRuby::Nilable<int32_t>{true, number_13}).value;
}
int32_t number_5() {
  return 9;
}
::BareRuby::Nilable<int32_t> pick_6(::BareRuby::aot::Object* self_14, bool c_15) {
  ::BareRuby::aot::Pin_1* pin_16{};
  ::BareRuby::aot::Pin_1 region_17{};
  pin_16 = ::BareRuby::aot::new_2(&region_17, 7);
  if (c_15) {
    pin_16 = nullptr;
  }
  if (pin_16 != nullptr) {
    return ::BareRuby::aot::number_3(pin_16);
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::aot::Pin_1* maybe_7(::BareRuby::aot::Object* self_18, ::BareRuby::aot::Pin_1* pin_19, bool c_20) {
  if (c_20) {
    return pin_19;
  } else {
    return nullptr;
  }
}
bool set_p_8(::BareRuby::aot::Object* self_21, ::BareRuby::aot::Pin_1* pin_22) {
  if (pin_22 != nullptr) {
    return true;
  } else {
    return false;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_23{&main_object};
    ::BareRuby::aot::Pin_1* pin_24{};
    ::BareRuby::aot::Pin_1* some_25{};
    ::BareRuby::Nilable<int32_t> a_26{};
    bool b_27{};
    ::BareRuby::Nilable<int32_t> c_28{};
    ::BareRuby::Nilable<int32_t> d_29{};
    ::BareRuby::Nilable<int32_t> e_30{};
    ::BareRuby::aot::Pin_1 region_31{};
    pin_24 = ::BareRuby::aot::new_2(&region_31, 3);
    some_25 = ::BareRuby::aot::maybe_7(self_23, pin_24, true);
    a_26 = ::BareRuby::aot::pick_6(self_23, true);
    b_27 = ::BareRuby::aot::set_p_8(self_23, some_25);
    if (some_25 != nullptr) {
      c_28 = ::BareRuby::aot::number_3(some_25);
    } else {
      c_28 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::number_5()};
    }
    d_29 = ::BareRuby::aot::number_3((some_25 != nullptr ? some_25 : pin_24));
    some_25 = pin_24;
    e_30 = ::BareRuby::aot::number_3(some_25);
  }
}

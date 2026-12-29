#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Led_2;
struct Object {
  ::BareRuby::Nilable<int32_t> top{};
};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
};
struct Led_2 {
  ::BareRuby::aot::Pin_1* pin{};
};
::BareRuby::Nilable<int32_t> count_11{};
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Led_2* new_4(::BareRuby::aot::Led_2*, ::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1*);
int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::Led_2*, ::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> number_8(::BareRuby::aot::Led_2*);
::BareRuby::Nilable<int32_t> count_9();
::BareRuby::Nilable<int32_t> pick_10(::BareRuby::aot::Object*, bool);
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_12, int32_t forwarded_13) {
  *region_12 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_12, forwarded_13);
  return region_12;
}
::BareRuby::aot::Led_2* new_4(::BareRuby::aot::Led_2* region_14, ::BareRuby::aot::Pin_1* forwarded_15) {
  *region_14 = ::BareRuby::aot::Led_2{};
  ::BareRuby::aot::initialize_7(region_14, forwarded_15);
  return region_14;
}
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1* self_16) {
  return self_16->number;
}
int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
  return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
}
::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::Led_2* self_19, ::BareRuby::aot::Pin_1* pin_20) {
  return (self_19->pin = pin_20);
}
::BareRuby::Nilable<int32_t> number_8(::BareRuby::aot::Led_2* self_21) {
  if (self_21->pin != nullptr) {
    return ::BareRuby::aot::number_5(self_21->pin);
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::Nilable<int32_t> count_9() {
  return count_11;
}
::BareRuby::Nilable<int32_t> pick_10(::BareRuby::aot::Object* self_22, bool c_23) {
  ::BareRuby::aot::Led_2* led_24{};
  ::BareRuby::aot::Led_2 region_25{};
  ::BareRuby::aot::Pin_1 region_26{};
  led_24 = ::BareRuby::aot::new_4(&region_25, ::BareRuby::aot::new_3(&region_26, 7));
  if (c_23) {
    led_24 = nullptr;
  }
  if (led_24 != nullptr) {
    return ::BareRuby::aot::number_8(led_24);
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_27{&main_object};
    ::BareRuby::Nilable<int32_t> a_28{};
    ::BareRuby::Nilable<int32_t> b_29{};
    ::BareRuby::Nilable<int32_t> c_30{};
    ::BareRuby::Nilable<int32_t> d_31{};
    {
      ::BareRuby::aot::count_11 = ::BareRuby::Nilable<int32_t>{true, 6};
    }
    self_27->top = ::BareRuby::Nilable<int32_t>{true, 5};
    ::BareRuby::aot::Pin_1 region_32{};
    a_28 = ::BareRuby::aot::number_5(::BareRuby::aot::new_3(&region_32, 4));
    b_29 = ::BareRuby::aot::pick_10(self_27, true);
    c_30 = ::BareRuby::aot::pick_10(self_27, false);
    d_31 = ::BareRuby::aot::count_9();
  }
}

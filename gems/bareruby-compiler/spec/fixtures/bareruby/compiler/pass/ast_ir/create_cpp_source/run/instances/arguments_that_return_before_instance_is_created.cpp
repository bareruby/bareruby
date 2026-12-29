#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
};
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Pin_1* maybe_3(::BareRuby::aot::Pin_1*, int32_t, bool);
::BareRuby::aot::Pin_1* copy_4(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1*);
int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object*, bool);
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_8, int32_t forwarded_9) {
  *region_8 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_8, forwarded_9);
  return region_8;
}
::BareRuby::aot::Pin_1* maybe_3(::BareRuby::aot::Pin_1* region_10, int32_t n_11, bool c_12) {
  int32_t arg_13{};
  if (c_12) {
    return nullptr;
  } else {
    arg_13 = n_11;
  }
  *region_10 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_10, arg_13);
  return region_10;
}
::BareRuby::aot::Pin_1* copy_4(::BareRuby::aot::Pin_1* region_14, ::BareRuby::aot::Pin_1* pin_15) {
  {
    return pin_15;
  }
}
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_1* self_16) {
  return self_16->number;
}
int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
  return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
}
::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object* self_19, bool c_20) {
  ::BareRuby::aot::Pin_1* pin_21{};
  int32_t arg_23{};
  ::BareRuby::aot::Pin_1 region_22{};
  if (c_20) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    arg_23 = 2;
  }
  pin_21 = ::BareRuby::aot::new_2(&region_22, arg_23);
  return ::BareRuby::aot::number_5(pin_21);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    ::BareRuby::Nilable<int32_t> a_25{};
    ::BareRuby::aot::Pin_1* b_26{};
    ::BareRuby::Nilable<int32_t> c_27{};
    ::BareRuby::aot::Pin_1 region_28{};
    a_25 = ::BareRuby::aot::pick_7(self_24, true);
    b_26 = ::BareRuby::aot::maybe_3(&region_28, 5, false);
    ::BareRuby::aot::Pin_1 region_29{};
    ::BareRuby::aot::Pin_1 region_30{};
    c_27 = ::BareRuby::aot::number_5(::BareRuby::aot::copy_4(&region_29, ::BareRuby::aot::new_2(&region_30, 3)));
  }
}

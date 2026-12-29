#include <cstdint>
#include "nilable.hpp"
#include "moving.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> mark{};
  ::BareRuby::Nilable<int32_t> number{};
};
::BareRuby::aot::Pin_1* make_2(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* make_3(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> mark_4(::BareRuby::aot::Pin_1*);
int32_t mark_set_5(::BareRuby::aot::Pin_1*, int32_t);
int32_t initialize_6(::BareRuby::aot::Pin_1*, int32_t);
int32_t number_7(::BareRuby::aot::Pin_1*);
int32_t number_8();
::BareRuby::aot::Pin_1* make_2(::BareRuby::aot::Pin_1* region_9) {
  int32_t arg_10{};
  arg_10 = ::BareRuby::aot::number_8();
  *region_9 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_9, arg_10);
  return region_9;
}
::BareRuby::aot::Pin_1* make_3(::BareRuby::aot::Pin_1* region_11, ::BareRuby::aot::Pin_1* pin_12) {
  int32_t arg_13{};
  arg_13 = ::BareRuby::aot::number_7(pin_12);
  *region_11 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_11, arg_13);
  return region_11;
}
::BareRuby::Nilable<int32_t> mark_4(::BareRuby::aot::Pin_1* self_14) {
  return self_14->mark;
}
int32_t mark_set_5(::BareRuby::aot::Pin_1* self_15, int32_t forwarded_16) {
  return (self_15->mark = ::BareRuby::Nilable<int32_t>{true, forwarded_16}).value;
}
int32_t initialize_6(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
  return (self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
}
int32_t number_7(::BareRuby::aot::Pin_1* self_19) {
  if (self_19->number.present) {
    return self_19->number.value;
  } else {
    return 4;
  }
}
int32_t number_8() {
  return 6;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    ::BareRuby::aot::Pin_1* pin_21{};
    bool a_22{};
    bool b_23{};
    ::BareRuby::Nilable<int32_t> c_24{};
    int32_t d_25{};
    ::BareRuby::aot::Pin_1* arg_29{};
    std::size_t choice_30{};
    ::BareRuby::aot::Pin_1 region_26{};
    ::BareRuby::aot::Pin_1 region_27{};
    ::BareRuby::aot::Pin_1 region_28{};
    pin_21 = ::BareRuby::aot::make_2(&region_26);
    a_22 = true;
    b_23 = true;
    while (a_22) {
      a_22 = b_23;
      b_23 = false;
      arg_29 = pin_21;
      choice_30 = ::BareRuby::moving::unused({{&region_27}, {&region_28}}, {pin_21});
      pin_21 = ::BareRuby::aot::make_3(::BareRuby::moving::chosen({&region_27, &region_28}, choice_30), arg_29);
      c_24 = ::BareRuby::aot::mark_4(pin_21);
      ::BareRuby::aot::mark_set_5(pin_21, 1);
    }
    d_25 = ::BareRuby::aot::number_7(pin_21);
  }
}

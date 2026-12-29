#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Led_2;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
  uint8_t switch_{2};
};
struct Led_2 {
  ::BareRuby::Nilable<int32_t> level{};
};
void initialize_3(::BareRuby::aot::Led_2*);
::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Led_2* new_5(::BareRuby::aot::Led_2*);
::BareRuby::Nilable<int32_t> number_6(::BareRuby::aot::Pin_1*);
bool initialize_7(::BareRuby::aot::Pin_1*, int32_t);
uint8_t on_p_8(::BareRuby::aot::Pin_1*);
uint8_t label_9(::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> level_10(::BareRuby::aot::Led_2*);
int32_t level_set_11(::BareRuby::aot::Led_2*, int32_t);
void initialize_3(::BareRuby::aot::Led_2* self_12) {
}
::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_7(region_13, forwarded_14);
  return region_13;
}
::BareRuby::aot::Led_2* new_5(::BareRuby::aot::Led_2* region_15) {
  *region_15 = ::BareRuby::aot::Led_2{};
  ::BareRuby::aot::initialize_3(region_15);
  return region_15;
}
::BareRuby::Nilable<int32_t> number_6(::BareRuby::aot::Pin_1* self_16) {
  return self_16->number;
}
bool initialize_7(::BareRuby::aot::Pin_1* self_17, int32_t number_18) {
  self_17->number = ::BareRuby::Nilable<int32_t>{true, number_18};
  return ((self_17->switch_ = static_cast<uint8_t>(true)) == 1);
}
uint8_t on_p_8(::BareRuby::aot::Pin_1* self_19) {
  return self_19->switch_;
}
uint8_t label_9(::BareRuby::aot::Pin_1* self_20) {
  return ::BareRuby::aot::on_p_8(self_20);
}
::BareRuby::Nilable<int32_t> level_10(::BareRuby::aot::Led_2* self_21) {
  return self_21->level;
}
int32_t level_set_11(::BareRuby::aot::Led_2* self_22, int32_t forwarded_23) {
  return (self_22->level = ::BareRuby::Nilable<int32_t>{true, forwarded_23}).value;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    ::BareRuby::aot::Pin_1* pin_25{};
    ::BareRuby::aot::Led_2* led_26{};
    ::BareRuby::Nilable<int32_t> a_27{};
    ::BareRuby::Nilable<int32_t> b_28{};
    ::BareRuby::Nilable<int32_t> c_29{};
    uint8_t d_30{2};
    ::BareRuby::aot::Pin_1 region_31{};
    ::BareRuby::aot::Led_2 region_32{};
    pin_25 = ::BareRuby::aot::new_4(&region_31, 4);
    led_26 = ::BareRuby::aot::new_5(&region_32);
    a_27 = ::BareRuby::aot::number_6(pin_25);
    b_28 = ::BareRuby::aot::level_10(led_26);
    ::BareRuby::aot::level_set_11(led_26, 7);
    c_29 = ::BareRuby::aot::level_10(led_26);
    d_30 = ::BareRuby::aot::label_9(pin_25);
  }
}

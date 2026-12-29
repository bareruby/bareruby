#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Blue_1;
struct Pin_2;
struct Object {};
struct Blue_1 {
  ::BareRuby::aot::Pin_2* pin{};
};
struct Pin_2 {
  ::BareRuby::Nilable<int32_t> number{};
};
::BareRuby::aot::Blue_1* new_3(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
::BareRuby::aot::Pin_2* new_4(::BareRuby::aot::Pin_2*, int32_t);
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_2*);
int32_t initialize_6(::BareRuby::aot::Pin_2*, int32_t);
::BareRuby::aot::Pin_2* pin_7(::BareRuby::aot::Blue_1*);
::BareRuby::aot::Pin_2* initialize_8(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
::BareRuby::aot::Pin_2* initialize_9(::BareRuby::aot::Blue_1*, ::BareRuby::aot::Pin_2*, int32_t);
::BareRuby::aot::Blue_1* new_3(::BareRuby::aot::Blue_1* region_10, ::BareRuby::aot::Pin_2* region_11, int32_t forwarded_12) {
  *region_10 = ::BareRuby::aot::Blue_1{};
  ::BareRuby::aot::initialize_9(region_10, region_11, forwarded_12);
  return region_10;
}
::BareRuby::aot::Pin_2* new_4(::BareRuby::aot::Pin_2* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Pin_2{};
  ::BareRuby::aot::initialize_6(region_13, forwarded_14);
  return region_13;
}
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Pin_2* self_15) {
  return self_15->number;
}
int32_t initialize_6(::BareRuby::aot::Pin_2* self_16, int32_t number_17) {
  return (self_16->number = ::BareRuby::Nilable<int32_t>{true, number_17}).value;
}
::BareRuby::aot::Pin_2* pin_7(::BareRuby::aot::Blue_1* self_18) {
  return self_18->pin;
}
::BareRuby::aot::Pin_2* initialize_8(::BareRuby::aot::Blue_1* self_19, ::BareRuby::aot::Pin_2* region_20, int32_t number_21) {
  return (self_19->pin = ::BareRuby::aot::new_4(region_20, number_21));
}
::BareRuby::aot::Pin_2* initialize_9(::BareRuby::aot::Blue_1* self_22, ::BareRuby::aot::Pin_2* region_23, int32_t number_24) {
  return ::BareRuby::aot::initialize_8(self_22, region_23, number_24);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    ::BareRuby::aot::Blue_1* blue_26{};
    ::BareRuby::Nilable<int32_t> a_27{};
    ::BareRuby::aot::Pin_2* arg_30{};
    ::BareRuby::aot::Blue_1 region_28{};
    ::BareRuby::aot::Pin_2 region_29{};
    blue_26 = ::BareRuby::aot::new_3(&region_28, &region_29, 4);
    a_27 = (arg_30 = ::BareRuby::aot::pin_7(blue_26), (arg_30 != nullptr ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::number_5(arg_30));
  }
}

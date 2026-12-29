#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  int32_t number{};
  bool on{};
};
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t, bool);
int32_t number_3(::BareRuby::aot::Pin_1*);
bool initialize_4(::BareRuby::aot::Pin_1*, int32_t, bool);
bool on_p_5(::BareRuby::aot::Pin_1*);
int32_t last_6(::BareRuby::aot::Object*, int32_t, int32_t);
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_7, int32_t forwarded_8, bool forwarded_9) {
  int32_t arg_10{};
  bool arg_11{};
  arg_10 = forwarded_8;
  arg_11 = forwarded_9;
  *region_7 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_7, arg_10, arg_11);
  return region_7;
}
int32_t number_3(::BareRuby::aot::Pin_1* self_12) {
  return self_12->number;
}
bool initialize_4(::BareRuby::aot::Pin_1* self_13, int32_t number_14, bool on_15) {
  self_13->number = number_14;
  return (self_13->on = on_15);
}
bool on_p_5(::BareRuby::aot::Pin_1* self_16) {
  return self_16->on;
}
int32_t last_6(::BareRuby::aot::Object* self_17, int32_t a_18, int32_t b_19) {
  return b_19;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    int32_t a_21{};
    ::BareRuby::Nilable<int32_t> b_22{};
    ::BareRuby::aot::Pin_1* pin_23{};
    ::BareRuby::aot::Pin_1 region_24{};
    int32_t arg_25{};
    ::BareRuby::aot::Pin_1 region_26{};
    int32_t arg_27{};
    ::BareRuby::aot::Pin_1 region_28{};
    a_21 = (arg_25 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_24, 1, true)), arg_27 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_26, 2, true)), ::BareRuby::aot::last_6(self_20, arg_25, arg_27));
    if (::BareRuby::aot::on_p_5((pin_23 = ::BareRuby::aot::new_2(&region_28, 3, false)))) {
      b_22 = ::BareRuby::Nilable<int32_t>{true, 1};
    } else if ((::BareRuby::aot::number_3(pin_23), true)) {
      b_22 = ::BareRuby::Nilable<int32_t>{true, 2};
    } else {
      b_22 = ::BareRuby::Nilable<int32_t>{};
    }
  }
}

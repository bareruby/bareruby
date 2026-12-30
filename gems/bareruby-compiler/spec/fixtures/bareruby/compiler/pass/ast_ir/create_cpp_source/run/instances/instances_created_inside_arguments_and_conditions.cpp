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
  *region_7 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_7, forwarded_8, forwarded_9);
  return region_7;
}
int32_t number_3(::BareRuby::aot::Pin_1* self_10) {
  return self_10->number;
}
bool initialize_4(::BareRuby::aot::Pin_1* self_11, int32_t number_12, bool on_13) {
  self_11->number = number_12;
  return (self_11->on = on_13);
}
bool on_p_5(::BareRuby::aot::Pin_1* self_14) {
  return self_14->on;
}
int32_t last_6(::BareRuby::aot::Object* self_15, int32_t a_16, int32_t b_17) {
  return b_17;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_18{&main_object};
    int32_t a_19{};
    ::BareRuby::Nilable<int32_t> b_20{};
    ::BareRuby::aot::Pin_1* pin_21{};
    ::BareRuby::aot::Pin_1 region_22{};
    int32_t arg_23{};
    ::BareRuby::aot::Pin_1 region_24{};
    int32_t arg_25{};
    ::BareRuby::aot::Pin_1 region_26{};
    a_19 = (arg_23 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_22, 1, true)), arg_25 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_24, 2, true)), ::BareRuby::aot::last_6(self_18, arg_23, arg_25));
    if (::BareRuby::aot::on_p_5((pin_21 = ::BareRuby::aot::new_2(&region_26, 3, false)))) {
      b_20 = ::BareRuby::Nilable<int32_t>{true, 1};
    } else if ((::BareRuby::aot::number_3(pin_21), true)) {
      b_20 = ::BareRuby::Nilable<int32_t>{true, 2};
    } else {
      b_20 = ::BareRuby::Nilable<int32_t>{};
    }
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> number{};
  uint8_t on{2};
};
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1*, int32_t, bool);
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1*);
bool initialize_4(::BareRuby::aot::Pin_1*, int32_t, bool);
uint8_t on_p_5(::BareRuby::aot::Pin_1*);
::BareRuby::Nilable<int32_t> last_6(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, ::BareRuby::Nilable<int32_t>);
::BareRuby::aot::Pin_1* new_2(::BareRuby::aot::Pin_1* region_7, int32_t forwarded_8, bool forwarded_9) {
  int32_t arg_10{};
  bool arg_11{};
  arg_10 = forwarded_8;
  arg_11 = forwarded_9;
  *region_7 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_7, arg_10, arg_11);
  return region_7;
}
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Pin_1* self_12) {
  return self_12->number;
}
bool initialize_4(::BareRuby::aot::Pin_1* self_13, int32_t number_14, bool on_15) {
  self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14};
  return ((self_13->on = static_cast<uint8_t>(on_15)) == 1);
}
uint8_t on_p_5(::BareRuby::aot::Pin_1* self_16) {
  return self_16->on;
}
::BareRuby::Nilable<int32_t> last_6(::BareRuby::aot::Object* self_17, ::BareRuby::Nilable<int32_t> a_18, ::BareRuby::Nilable<int32_t> b_19) {
  return b_19;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    ::BareRuby::Nilable<int32_t> a_21{};
    ::BareRuby::Nilable<int32_t> b_22{};
    ::BareRuby::aot::Pin_1* pin_23{};
    ::BareRuby::aot::Pin_1 region_24{};
    ::BareRuby::Nilable<int32_t> arg_25{};
    ::BareRuby::aot::Pin_1 region_26{};
    ::BareRuby::Nilable<int32_t> arg_27{};
    ::BareRuby::aot::Pin_1 region_28{};
    a_21 = (arg_25 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_24, 1, true)), arg_27 = ::BareRuby::aot::number_3(::BareRuby::aot::new_2(&region_26, 2, true)), ::BareRuby::aot::last_6(self_20, arg_25, arg_27));
    if ((::BareRuby::aot::on_p_5((pin_23 = ::BareRuby::aot::new_2(&region_28, 3, false)))) == 1) {
      b_22 = ::BareRuby::Nilable<int32_t>{true, 1};
    } else if ((::BareRuby::aot::number_3(pin_23)).present) {
      b_22 = ::BareRuby::Nilable<int32_t>{true, 2};
    } else {
      b_22 = ::BareRuby::Nilable<int32_t>{};
    }
  }
}

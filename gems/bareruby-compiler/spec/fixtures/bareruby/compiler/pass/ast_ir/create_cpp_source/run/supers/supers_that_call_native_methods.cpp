#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Led_1;
struct Object {};
struct Led_1 : ::BareRuby::aot::Pin {};
::BareRuby::aot::Led_1* new_2(::BareRuby::aot::Led_1*, int32_t);
int32_t initialize_3(::BareRuby::aot::Led_1*, int32_t);
::BareRuby::Nilable<int32_t> add_4(::BareRuby::aot::Led_1*, int32_t, ::BareRuby::Nilable<int32_t>);
int32_t far_5(::BareRuby::aot::Led_1*, int32_t);
::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object*, bool);
void total_7(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
::BareRuby::aot::Led_1* new_2(::BareRuby::aot::Led_1* region_8, int32_t forwarded_9) {
  *region_8 = ::BareRuby::aot::Led_1{};
  ::BareRuby::aot::initialize_3(region_8, forwarded_9);
  return region_8;
}
int32_t initialize_3(::BareRuby::aot::Led_1* self_10, int32_t level_11) {
  return (self_10->level = ::BareRuby::Nilable<int32_t>{true, level_11}).value;
}
::BareRuby::Nilable<int32_t> add_4(::BareRuby::aot::Led_1* self_12, int32_t a_13, ::BareRuby::Nilable<int32_t> b_14) {
  int32_t arg_15{};
  ::BareRuby::Nilable<int32_t> arg_16{};
  return (arg_15 = a_13, arg_16 = b_14, (arg_16.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Pin::add(self_12, arg_15, arg_16.value)} : (::BareRuby::Pin::add_nil(self_12, arg_15), ::BareRuby::Nilable<int32_t>{})));
}
int32_t far_5(::BareRuby::aot::Led_1* self_17, int32_t a_18) {
  return ::BareRuby::Pin::far(static_cast<int64_t>(a_18));
}
::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_19, bool c_20) {
  if (c_20) {
    return ::BareRuby::Nilable<int32_t>{true, 4};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
void total_7(::BareRuby::aot::Object* self_21, ::BareRuby::Nilable<int32_t> sum_22) {
  ::BareRuby::Object::show((sum_22.present ? 1 : 2));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_23{&main_object};
    ::BareRuby::aot::Led_1* led_24{};
    ::BareRuby::aot::Led_1* arg_26{};
    ::BareRuby::Nilable<int32_t> arg_27{};
    ::BareRuby::aot::Led_1* arg_28{};
    ::BareRuby::Nilable<int32_t> arg_29{};
    ::BareRuby::aot::Led_1 region_25{};
    led_24 = ::BareRuby::aot::new_2(&region_25, 3);
    ::BareRuby::aot::total_7(self_23, (arg_26 = led_24, arg_27 = ::BareRuby::aot::maybe_6(self_23, true), ::BareRuby::aot::add_4(arg_26, 1, arg_27)));
    ::BareRuby::aot::total_7(self_23, (arg_28 = led_24, arg_29 = ::BareRuby::aot::maybe_6(self_23, false), ::BareRuby::aot::add_4(arg_28, 1, arg_29)));
    ::BareRuby::Object::show(::BareRuby::aot::far_5(led_24, 5));
  }
}

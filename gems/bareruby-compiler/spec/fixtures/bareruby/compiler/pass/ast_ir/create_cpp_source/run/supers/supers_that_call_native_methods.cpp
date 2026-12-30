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
  return (b_14.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Pin::add(self_12, a_13, b_14.value)} : (::BareRuby::Pin::add_nil(self_12, a_13), ::BareRuby::Nilable<int32_t>{}));
}
int32_t far_5(::BareRuby::aot::Led_1* self_15, int32_t a_16) {
  return ::BareRuby::Pin::far(static_cast<int64_t>(a_16));
}
::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_17, bool c_18) {
  if (c_18) {
    return ::BareRuby::Nilable<int32_t>{true, 4};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
void total_7(::BareRuby::aot::Object* self_19, ::BareRuby::Nilable<int32_t> sum_20) {
  ::BareRuby::Object::show((sum_20.present ? 1 : 2));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_21{&main_object};
    ::BareRuby::aot::Led_1* led_22{};
    ::BareRuby::Nilable<int32_t> arg_24{};
    ::BareRuby::Nilable<int32_t> arg_25{};
    ::BareRuby::aot::Led_1 region_23{};
    led_22 = ::BareRuby::aot::new_2(&region_23, 3);
    ::BareRuby::aot::total_7(self_21, (arg_24 = ::BareRuby::aot::maybe_6(self_21, true), ::BareRuby::aot::add_4(led_22, 1, arg_24)));
    ::BareRuby::aot::total_7(self_21, (arg_25 = ::BareRuby::aot::maybe_6(self_21, false), ::BareRuby::aot::add_4(led_22, 1, arg_25)));
    ::BareRuby::Object::show(::BareRuby::aot::far_5(led_22, 5));
  }
}

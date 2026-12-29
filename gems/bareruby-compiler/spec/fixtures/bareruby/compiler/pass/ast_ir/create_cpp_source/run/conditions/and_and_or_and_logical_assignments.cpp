#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
uint8_t tri_2(::BareRuby::aot::Object*, bool);
int32_t take_3(::BareRuby::aot::Object*, int32_t);
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_4, bool c_5) {
  if (c_5) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
uint8_t tri_2(::BareRuby::aot::Object* self_6, bool c_7) {
  if (c_7) {
    return static_cast<uint8_t>(true);
  } else {
    return 2;
  }
}
int32_t take_3(::BareRuby::aot::Object* self_8, int32_t n_9) {
  return n_9;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_10{&main_object};
    bool t_11{};
    int32_t y_12{};
    ::BareRuby::Nilable<float> z_13{};
    uint8_t b_14{2};
    ::BareRuby::Nilable<int32_t> v_15{};
    int32_t a_16{};
    int32_t u_17{};
    int32_t e_18{};
    float w_19{};
    ::BareRuby::Nilable<int32_t> left_20{};
    uint8_t left_21{};
    ::BareRuby::Nilable<int32_t> left_22{};
    t_11 = true;
    if ((left_20 = ::BareRuby::aot::maybe_1(self_10, t_11)).present) {
      y_12 = left_20.value;
    } else {
      y_12 = 5;
    }
    if ((::BareRuby::aot::maybe_1(self_10, t_11)).present) {
      z_13 = ::BareRuby::Nilable<float>{true, 2.5f};
    } else {
      z_13 = ::BareRuby::Nilable<float>{};
    }
    if ((left_21 = ::BareRuby::aot::tri_2(self_10, t_11)) == 1) {
      b_14 = static_cast<uint8_t>(t_11);
    } else {
      b_14 = left_21;
    }
    if (t_11) {
      b_14 = 2;
    }
    if (!(t_11)) {
      b_14 = 2;
    }
    v_15 = ::BareRuby::aot::maybe_1(self_10, t_11);
    if (!(v_15.present)) {
      v_15 = ::BareRuby::Nilable<int32_t>{true, 3};
    }
    a_16 = ::BareRuby::aot::take_3(self_10, ((left_22 = ::BareRuby::aot::maybe_1(self_10, t_11)).present ? left_22.value : 8));
    u_17 = ::BareRuby::aot::take_3(self_10, v_15.value);
    e_18 = ::BareRuby::aot::take_3(self_10, 4);
    1;
    w_19 = 2.5f;
  }
}

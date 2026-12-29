#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t level_1(int32_t);
void level_set_2(int32_t, int32_t);
bool level_set_3(int32_t);
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
int32_t level_1(int32_t self_5) {
  return 1;
}
void level_set_2(int32_t self_6, int32_t v_7) {
}
bool level_set_3(int32_t v_8) {
  return false;
}
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_9, bool c_10, int32_t v_11) {
  if (c_10) {
    return ::BareRuby::Nilable<int32_t>{true, v_11};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_12{&main_object};
    ::BareRuby::Nilable<int32_t> x_13{};
    int32_t a_14{};
    int32_t b_15{};
    ::BareRuby::Nilable<int32_t> c_16{};
    ::BareRuby::Nilable<int32_t> d_17{};
    ::BareRuby::Nilable<int32_t> e_18{};
    ::BareRuby::Nilable<int32_t> f_19{};
    ::BareRuby::Nilable<int32_t> forwarded_20{};
    ::BareRuby::Nilable<int32_t> forwarded_21{};
    ::BareRuby::Nilable<int32_t> arg_22{};
    int32_t arg_23{};
    ::BareRuby::Nilable<int32_t> arg_24{};
    int32_t arg_25{};
    ::BareRuby::Nilable<int32_t> left_26{};
    x_13 = ::BareRuby::aot::pick_4(self_12, true, 3);
    if (x_13.present) {
      a_14 = (::BareRuby::aot::level_set_2(x_13.value, 1), 1);
    } else {
      a_14 = (::BareRuby::aot::level_set_3(1), 1);
    }
    arg_22 = ::BareRuby::aot::pick_4(self_12, false, 3);
    arg_23 = ((::BareRuby::aot::pick_4(self_12, true, 4)).present ? 5 : 6);
    if (arg_22.present) {
      b_15 = (::BareRuby::aot::level_set_2(arg_22.value, arg_23), arg_23);
    } else {
      b_15 = (::BareRuby::aot::level_set_3(arg_23), arg_23);
    }
    if (x_13.present) {
      ::BareRuby::aot::level_set_2(x_13.value, 2);
    } else {
      ::BareRuby::aot::level_set_3(2);
    }
    if (x_13.present) {
      c_16 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(x_13.value, 7), 7)};
    } else {
      c_16 = ::BareRuby::Nilable<int32_t>{};
    }
    arg_24 = ::BareRuby::aot::pick_4(self_12, false, 3);
    if (arg_24.present) {
      d_17 = ::BareRuby::Nilable<int32_t>{true, (arg_25 = ((::BareRuby::aot::pick_4(self_12, true, 4)).present ? 5 : 6), ::BareRuby::aot::level_set_2(arg_24.value, arg_25), arg_25)};
    } else {
      d_17 = ::BareRuby::Nilable<int32_t>{};
    }
    if (x_13.present) {
      ::BareRuby::aot::level_set_2(x_13.value, 8);
    }
    {
      forwarded_20 = x_13;
      if ((left_26 = (forwarded_20.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_1(forwarded_20.value)} : ::BareRuby::Nilable<int32_t>{})).present) {
        e_18 = ::BareRuby::Nilable<int32_t>{true, left_26.value};
      } else {
        if (forwarded_20.present) {
          e_18 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(forwarded_20.value, 9), 9)};
        } else {
          e_18 = ::BareRuby::Nilable<int32_t>{};
        }
      }
    }
    {
      forwarded_21 = x_13;
      if (((forwarded_21.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_1(forwarded_21.value)} : ::BareRuby::Nilable<int32_t>{})).present) {
        if (forwarded_21.present) {
          f_19 = ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(forwarded_21.value, 10), 10)};
        } else {
          f_19 = ::BareRuby::Nilable<int32_t>{};
        }
      } else {
        f_19 = ::BareRuby::Nilable<int32_t>{};
      }
    }
  }
}

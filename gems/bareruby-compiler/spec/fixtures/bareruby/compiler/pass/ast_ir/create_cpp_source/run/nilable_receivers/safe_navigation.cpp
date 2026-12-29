#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t add_1(int32_t, int32_t);
float big_2(int32_t);
bool flag_3(int32_t);
void none_4(int32_t);
int32_t to_i_5(bool);
int32_t size_6();
::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object*, bool, int32_t);
bool pick_8(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> last_9(::BareRuby::aot::Object*, bool);
int32_t add_1(int32_t self_10, int32_t a_11) {
  return a_11;
}
float big_2(int32_t self_12) {
  return 2.5f;
}
bool flag_3(int32_t self_13) {
  return false;
}
void none_4(int32_t self_14) {
}
int32_t to_i_5(bool self_15) {
  return 1;
}
int32_t size_6() {
  return 5;
}
::BareRuby::Nilable<int32_t> pick_7(::BareRuby::aot::Object* self_16, bool c_17, int32_t v_18) {
  if (c_17) {
    return ::BareRuby::Nilable<int32_t>{true, v_18};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
bool pick_8(::BareRuby::aot::Object* self_19, bool c_20) {
  if (c_20) {
    return true;
  } else {
    return false;
  }
}
::BareRuby::Nilable<int32_t> last_9(::BareRuby::aot::Object* self_21, bool c_22) {
  ::BareRuby::Nilable<int32_t> arg_23{};
  arg_23 = ::BareRuby::aot::pick_7(self_21, c_22, 3);
  if (arg_23.present) {
    return ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_23.value, ((::BareRuby::aot::pick_7(self_21, true, 4)).present ? 5 : 6))};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    ::BareRuby::Nilable<int32_t> x_25{};
    ::BareRuby::Nilable<int32_t> a_26{};
    ::BareRuby::Nilable<float> b_27{};
    ::BareRuby::Nilable<int32_t> c_28{};
    ::BareRuby::Nilable<int32_t> d_29{};
    int32_t f_30{};
    int32_t h_31{};
    ::BareRuby::Nilable<int32_t> i_32{};
    ::BareRuby::Nilable<int32_t> arg_33{};
    ::BareRuby::Nilable<int32_t> arg_34{};
    uint8_t arg_35{};
    bool arg_36{};
    ::BareRuby::Nilable<int32_t> arg_37{};
    x_25 = ::BareRuby::aot::pick_7(self_24, true, 0);
    if (x_25.present) {
      a_26 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(x_25.value, 1)};
    } else {
      a_26 = ::BareRuby::Nilable<int32_t>{};
    }
    arg_33 = ::BareRuby::aot::pick_7(self_24, false, 3);
    if (arg_33.present) {
      b_27 = ::BareRuby::Nilable<float>{true, ::BareRuby::aot::big_2(arg_33.value)};
    } else {
      b_27 = ::BareRuby::Nilable<float>{};
    }
    arg_35 = (arg_34 = ::BareRuby::aot::pick_7(self_24, true, 3), (arg_34.present ? static_cast<uint8_t>(::BareRuby::aot::flag_3(arg_34.value)) : 2));
    if (arg_35 != 2) {
      c_28 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::to_i_5(arg_35 == 1)};
    } else {
      c_28 = ::BareRuby::Nilable<int32_t>{};
    }
    arg_36 = ::BareRuby::aot::pick_8(self_24, true);
    if (arg_36) {
      d_29 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::size_6()};
    } else {
      d_29 = ::BareRuby::Nilable<int32_t>{};
    }
    f_30 = ::BareRuby::aot::add_1(4, 2);
    if (x_25.present) {
      ::BareRuby::aot::none_4(x_25.value);
    }
    if (x_25.present) {
      ::BareRuby::aot::add_1(x_25.value, 3);
    }
    arg_37 = ::BareRuby::aot::pick_7(self_24, true, 3);
    if (arg_37.present) {
      ::BareRuby::aot::add_1(arg_37.value, 4);
    }
    if (((x_25.present ? static_cast<uint8_t>(::BareRuby::aot::flag_3(x_25.value)) : 2)) == 1) {
      h_31 = 1;
    } else {
      h_31 = 2;
    }
    i_32 = ::BareRuby::aot::last_9(self_24, false);
  }
}

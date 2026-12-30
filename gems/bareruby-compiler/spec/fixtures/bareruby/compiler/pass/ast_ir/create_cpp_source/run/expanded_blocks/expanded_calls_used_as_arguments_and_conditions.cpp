#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
int32_t pair_2(::BareRuby::aot::Object*, int32_t, int32_t);
int32_t pair_3(::BareRuby::aot::Object*, bool, int32_t);
void pair_4(::BareRuby::aot::Object*, bool);
int32_t group_5(::BareRuby::aot::Object*, bool);
int32_t passed_6(::BareRuby::aot::Object*, bool);
int32_t tested_7(::BareRuby::aot::Object*, bool);
int32_t held_8(::BareRuby::aot::Object*, bool);
bool left_9(::BareRuby::aot::Object*, bool);
int32_t looped_10(::BareRuby::aot::Object*, bool);
void empty_11(::BareRuby::aot::Object*, bool);
bool flag_1(::BareRuby::aot::Object* self_12, bool b_13) {
  return b_13;
}
int32_t pair_2(::BareRuby::aot::Object* self_14, int32_t a_15, int32_t b_16) {
  return b_16;
}
int32_t pair_3(::BareRuby::aot::Object* self_17, bool a_18, int32_t b_19) {
  return b_19;
}
void pair_4(::BareRuby::aot::Object* self_20, bool a_21) {
}
int32_t group_5(::BareRuby::aot::Object* self_22, bool c_23) {
  return ::BareRuby::aot::pair_2(self_22, (::BareRuby::aot::flag_1(self_22, c_23), 1), 2);
}
int32_t passed_6(::BareRuby::aot::Object* self_24, bool c_25) {
  ::BareRuby::aot::Object* self_26{};
  return ::BareRuby::aot::pair_2(self_24, 1, (self_26 = self_24, (::BareRuby::aot::flag_1(self_24, c_25), 8)));
}
int32_t tested_7(::BareRuby::aot::Object* self_27, bool c_28) {
  ::BareRuby::aot::Object* self_29{};
  if ((self_29 = self_27, c_28)) {
    return 1;
  } else {
    return 2;
  }
}
int32_t held_8(::BareRuby::aot::Object* self_30, bool c_31) {
  ::BareRuby::aot::Object* self_32{};
  int32_t arg_33{};
  {
    self_32 = self_30;
    {
      if (c_31) {
        arg_33 = 6;
        goto end_1;
      }
      arg_33 = 9;
    }
    end_1:;
  }
  return ::BareRuby::aot::pair_3(self_30, c_31, arg_33);
}
bool left_9(::BareRuby::aot::Object* self_34, bool c_35) {
  ::BareRuby::aot::Object* self_36{};
  bool value_37{};
  {
    self_36 = self_34;
    {
      if (c_35) {
        value_37 = false;
        goto end_2;
      }
      value_37 = true;
    }
    end_2:;
  }
  if (value_37) {
    return c_35;
  } else {
    return false;
  }
}
int32_t looped_10(::BareRuby::aot::Object* self_38, bool c_39) {
  ::BareRuby::aot::Object* self_40{};
  bool arg_41{};
  int32_t arg_42{};
  arg_41 = c_39;
  {
    self_40 = self_38;
    {
      while (c_39) {
        c_39 = false;
      }
      arg_42 = 5;
    }
  }
  return ::BareRuby::aot::pair_3(self_38, arg_41, arg_42);
}
void empty_11(::BareRuby::aot::Object* self_43, bool c_44) {
  ::BareRuby::aot::Object* self_45{};
  ((self_45 = self_43, static_cast<void>((::BareRuby::aot::flag_1(self_43, c_44), static_cast<void>(0)))), ::BareRuby::aot::pair_4(self_43, c_44));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_46{&main_object};
    ::BareRuby::aot::group_5(self_46, true);
    ::BareRuby::aot::passed_6(self_46, true);
    ::BareRuby::aot::tested_7(self_46, false);
    ::BareRuby::aot::held_8(self_46, true);
    ::BareRuby::aot::left_9(self_46, true);
    ::BareRuby::aot::looped_10(self_46, true);
    ::BareRuby::aot::empty_11(self_46, true);
  }
}

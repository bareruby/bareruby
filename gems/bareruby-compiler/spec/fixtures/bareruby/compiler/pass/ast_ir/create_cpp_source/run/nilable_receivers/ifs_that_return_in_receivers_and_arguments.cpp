#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t add_1(int32_t, int32_t);
bool level_set_2(int32_t, int32_t);
int32_t add_3(int32_t);
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
int32_t both_5(::BareRuby::aot::Object*, bool, bool);
::BareRuby::Nilable<int32_t> safe_6(::BareRuby::aot::Object*, bool, bool);
::BareRuby::Nilable<int32_t> receiver_7(::BareRuby::aot::Object*, bool, bool);
::BareRuby::Nilable<int32_t> assign_8(::BareRuby::aot::Object*, bool, bool);
int32_t never_9(::BareRuby::aot::Object*, bool);
int32_t add_1(int32_t self_10, int32_t a_11) {
  return a_11;
}
bool level_set_2(int32_t self_12, int32_t v_13) {
  return true;
}
int32_t add_3(int32_t a_14) {
  return a_14;
}
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_15, bool c_16, int32_t v_17) {
  if (c_16) {
    return ::BareRuby::Nilable<int32_t>{true, v_17};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t both_5(::BareRuby::aot::Object* self_18, bool c_19, bool d_20) {
  int32_t x_21{};
  ::BareRuby::Nilable<int32_t> arg_22{};
  int32_t arg_23{};
  arg_22 = ::BareRuby::aot::pick_4(self_18, c_19, 3);
  if (d_20) {
    return 1;
  } else {
    arg_23 = 2;
  }
  if (arg_22.present) {
    x_21 = ::BareRuby::aot::add_1(arg_22.value, arg_23);
  } else {
    x_21 = ::BareRuby::aot::add_3(arg_23);
  }
  return x_21;
}
::BareRuby::Nilable<int32_t> safe_6(::BareRuby::aot::Object* self_24, bool c_25, bool d_26) {
  ::BareRuby::Nilable<int32_t> x_27{};
  ::BareRuby::Nilable<int32_t> arg_28{};
  int32_t arg_29{};
  arg_28 = ::BareRuby::aot::pick_4(self_24, c_25, 3);
  if (arg_28.present) {
    if (d_26) {
      return ::BareRuby::Nilable<int32_t>{true, 1};
    } else {
      arg_29 = 2;
    }
    x_27 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_28.value, arg_29)};
  } else {
    x_27 = ::BareRuby::Nilable<int32_t>{};
  }
  return x_27;
}
::BareRuby::Nilable<int32_t> receiver_7(::BareRuby::aot::Object* self_30, bool c_31, bool d_32) {
  ::BareRuby::Nilable<int32_t> arg_33{};
  if (c_31) {
    if (d_32) {
      return ::BareRuby::Nilable<int32_t>{true, 1};
    } else {
      arg_33 = ::BareRuby::Nilable<int32_t>{true, 2};
    }
  } else {
    arg_33 = ::BareRuby::Nilable<int32_t>{};
  }
  if (arg_33.present) {
    return ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_1(arg_33.value, 3)};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::Nilable<int32_t> assign_8(::BareRuby::aot::Object* self_34, bool c_35, bool d_36) {
  ::BareRuby::Nilable<int32_t> arg_37{};
  int32_t arg_38{};
  arg_37 = ::BareRuby::aot::pick_4(self_34, c_35, 3);
  if (arg_37.present) {
    if (d_36) {
      return ::BareRuby::Nilable<int32_t>{true, 1};
    } else {
      arg_38 = 2;
    }
    return ::BareRuby::Nilable<int32_t>{true, (::BareRuby::aot::level_set_2(arg_37.value, arg_38), arg_38)};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t never_9(::BareRuby::aot::Object* self_39, bool d_40) {
  return 4;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_41{&main_object};
    int32_t a_42{};
    int32_t b_43{};
    ::BareRuby::Nilable<int32_t> c_44{};
    ::BareRuby::Nilable<int32_t> d_45{};
    ::BareRuby::Nilable<int32_t> e_46{};
    ::BareRuby::Nilable<int32_t> f_47{};
    ::BareRuby::Nilable<int32_t> g_48{};
    ::BareRuby::Nilable<int32_t> h_49{};
    int32_t i_50{};
    a_42 = ::BareRuby::aot::both_5(self_41, true, true);
    b_43 = ::BareRuby::aot::both_5(self_41, false, false);
    c_44 = ::BareRuby::aot::safe_6(self_41, true, true);
    d_45 = ::BareRuby::aot::safe_6(self_41, false, true);
    e_46 = ::BareRuby::aot::receiver_7(self_41, true, true);
    f_47 = ::BareRuby::aot::receiver_7(self_41, false, true);
    g_48 = ::BareRuby::aot::assign_8(self_41, true, false);
    h_49 = ::BareRuby::aot::assign_8(self_41, false, true);
    i_50 = ::BareRuby::aot::never_9(self_41, true);
  }
}

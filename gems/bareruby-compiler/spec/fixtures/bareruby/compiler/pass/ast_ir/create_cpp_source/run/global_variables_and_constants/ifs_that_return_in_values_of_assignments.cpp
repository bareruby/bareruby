#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> level_7{};
int32_t value_8{};
bool value_8_initialized{};
int32_t value_9{};
bool value_9_initialized{};
int32_t set_1(::BareRuby::aot::Object*, bool);
int32_t take_2(int32_t, int32_t);
int32_t take_3(int32_t, int32_t);
int32_t get_4(bool);
int32_t put_5(bool, int32_t);
int32_t fill_6(bool, int32_t);
int32_t set_1(::BareRuby::aot::Object* self_10, bool c_11) {
  if (c_11) {
    return 3;
  } else {
    level_7 = ::BareRuby::Nilable<int32_t>{true, 4};
  }
  return 5;
}
int32_t take_2(int32_t a_12, int32_t b_13) {
  return b_13;
}
int32_t take_3(int32_t a_14, int32_t b_15) {
  return b_15;
}
int32_t get_4(bool c_16) {
  if (value_8_initialized) {
    return value_8;
  } else {
    if (c_16) {
      return 6;
    } else {
      value_8 = 7;
    }
    value_8_initialized = true;
    return value_8;
  }
}
int32_t put_5(bool c_17, int32_t n_18) {
  int32_t arg_19{};
  if (c_17) {
    return 8;
  } else {
    value_8 = 9;
  }
  value_8_initialized = true;
  arg_19 = value_8;
  return ::BareRuby::aot::take_2(n_18, arg_19);
}
int32_t fill_6(bool c_20, int32_t n_21) {
  int32_t arg_22{};
  int32_t assigned_23{};
  if (value_9_initialized && value_8_initialized) std::terminate();
  if (!value_9_initialized && !value_8_initialized) std::terminate();
  if (c_20) {
    return 2;
  } else {
    assigned_23 = 3;
  }
  if (value_9_initialized && value_8_initialized) std::terminate();
  if (value_8_initialized) {
    value_8 = assigned_23;
  } else {
    value_9 = assigned_23;
    value_9_initialized = true;
  }
  arg_22 = assigned_23;
  return ::BareRuby::aot::take_3(n_21, arg_22);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    int32_t d_25{};
    int32_t e_26{};
    int32_t a_27{};
    int32_t b_28{};
    int32_t f_29{};
    int32_t g_30{};
    d_25 = ::BareRuby::aot::get_4(true);
    e_26 = ::BareRuby::aot::get_4(false);
    {
      int32_t assigned_31{};
      assigned_31 = 1;
      if (::BareRuby::aot::value_9_initialized && ::BareRuby::aot::value_8_initialized) std::terminate();
      if (::BareRuby::aot::value_8_initialized) {
        ::BareRuby::aot::value_8 = assigned_31;
      } else {
        ::BareRuby::aot::value_9 = assigned_31;
        ::BareRuby::aot::value_9_initialized = true;
      }
    }
    a_27 = ::BareRuby::aot::set_1(self_24, true);
    b_28 = ::BareRuby::aot::set_1(self_24, false);
    f_29 = ::BareRuby::aot::put_5(false, 1);
    g_30 = ::BareRuby::aot::fill_6(false, 1);
  }
}

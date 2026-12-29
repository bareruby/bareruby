#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
bool both_2(::BareRuby::aot::Object*, bool, bool);
bool either_3(::BareRuby::aot::Object*, bool, bool);
int32_t drop_4(::BareRuby::aot::Object*, bool, bool);
bool flag_1(::BareRuby::aot::Object* self_5, bool b_6) {
  return b_6;
}
bool both_2(::BareRuby::aot::Object* self_7, bool c_8, bool d_9) {
  bool arg_10{};
  bool value_11{};
  if (c_8) {
    return true;
  } else {
    value_11 = d_9;
  }
  if (value_11) {
    arg_10 = d_9;
  } else {
    arg_10 = false;
  }
  return ::BareRuby::aot::flag_1(self_7, arg_10);
}
bool either_3(::BareRuby::aot::Object* self_12, bool c_13, bool d_14) {
  bool x_15{};
  bool value_16{};
  if (c_13) {
    return false;
  } else {
    value_16 = d_14;
  }
  if (value_16) {
    x_15 = true;
  } else {
    x_15 = d_14;
  }
  return x_15;
}
int32_t drop_4(::BareRuby::aot::Object* self_17, bool c_18, bool d_19) {
  bool value_20{};
  if (c_18) {
    return 1;
  } else {
    value_20 = d_19;
  }
  if (value_20) {
    ::BareRuby::aot::flag_1(self_17, d_19);
  }
  return 2;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_21{&main_object};
    ::BareRuby::aot::both_2(self_21, true, false);
    ::BareRuby::aot::either_3(self_21, true, false);
    ::BareRuby::aot::drop_4(self_21, true, false);
  }
}

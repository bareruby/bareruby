#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
int32_t first_2(::BareRuby::aot::Object*, bool, bool);
int32_t second_3(::BareRuby::aot::Object*, bool, bool);
int32_t later_4(::BareRuby::aot::Object*, bool, bool);
bool flag_1(::BareRuby::aot::Object* self_5, bool b_6) {
  return b_6;
}
int32_t first_2(::BareRuby::aot::Object* self_7, bool c_8, bool d_9) {
  bool value_10{};
  ::BareRuby::aot::flag_1(self_7, d_9);
  if (c_8) {
    return 1;
  } else {
    value_10 = d_9;
  }
  if (value_10) {
    return 2;
  } else {
    return 3;
  }
}
int32_t second_3(::BareRuby::aot::Object* self_11, bool c_12, bool d_13) {
  bool value_14{};
  if (d_13) {
    return 4;
  } else {
    if (c_12) {
      return 5;
    } else {
      value_14 = d_13;
    }
    if (value_14) {
      return 6;
    } else {
      return 7;
    }
  }
}
int32_t later_4(::BareRuby::aot::Object* self_15, bool c_16, bool d_17) {
  bool match_18{};
  bool value_19{};
  match_18 = d_17;
  if (!match_18) {
    if (c_16) {
      return 8;
    } else {
      value_19 = d_17;
    }
    match_18 = value_19;
  }
  if (match_18) {
    return 9;
  } else {
    return 10;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    ::BareRuby::aot::first_2(self_20, true, false);
    ::BareRuby::aot::second_3(self_20, true, false);
    ::BareRuby::aot::later_4(self_20, true, false);
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> left_2(::BareRuby::aot::Object*, bool, bool);
bool again_3(::BareRuby::aot::Object*, bool, bool);
bool flag_1(::BareRuby::aot::Object* self_4, bool b_5) {
  return b_5;
}
::BareRuby::Nilable<int32_t> left_2(::BareRuby::aot::Object* self_6, bool c_7, bool d_8) {
  bool value_9{};
  while (true) {
    if (c_7) {
      return ::BareRuby::Nilable<int32_t>{true, 8};
    } else {
      value_9 = d_8;
    }
    if (!(value_9)) {
      return ::BareRuby::Nilable<int32_t>{};
    }
    d_8 = false;
  }
}
bool again_3(::BareRuby::aot::Object* self_10, bool c_11, bool d_12) {
  bool value_13{};
  while (true) {
    d_12 = ::BareRuby::aot::flag_1(self_10, c_11);
    if (c_11) {
      value_13 = c_11;
    } else {
      c_11 = true;
      continue;
    }
    if (value_13) {
      break;
    }
    d_12 = false;
  }
  return d_12;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::aot::left_2(self_14, true, false);
    ::BareRuby::aot::again_3(self_14, false, true);
  }
}

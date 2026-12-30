#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float pick_1(::BareRuby::aot::Object*, int32_t, float, int32_t);
int32_t take_2(::BareRuby::aot::Object*, int32_t);
float first_3(::BareRuby::aot::Object*, bool, int32_t);
int32_t only_4(::BareRuby::aot::Object*, bool);
float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7, int32_t d_8) {
  return b_7;
}
int32_t take_2(::BareRuby::aot::Object* self_9, int32_t n_10) {
  return n_10;
}
float first_3(::BareRuby::aot::Object* self_11, bool c_12, int32_t a_13) {
  float arg_14{};
  if (c_12) {
    return 1.5f;
  } else {
    arg_14 = 2.5f;
  }
  return ::BareRuby::aot::pick_1(self_11, a_13, arg_14, a_13);
}
int32_t only_4(::BareRuby::aot::Object* self_15, bool c_16) {
  int32_t arg_17{};
  if (c_16) {
    return 1;
  } else {
    arg_17 = 2;
  }
  return ::BareRuby::aot::take_2(self_15, arg_17);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_18{&main_object};
    ::BareRuby::aot::first_3(self_18, true, 1);
    ::BareRuby::aot::only_4(self_18, true);
  }
}

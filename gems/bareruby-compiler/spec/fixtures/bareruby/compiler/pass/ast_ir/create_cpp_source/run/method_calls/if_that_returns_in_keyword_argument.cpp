#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float area_1(::BareRuby::aot::Object*, int32_t, float, int32_t);
float first_2(::BareRuby::aot::Object*, bool, int32_t);
float area_1(::BareRuby::aot::Object* self_3, int32_t width_4, float height_5, int32_t scale_6) {
  return height_5;
}
float first_2(::BareRuby::aot::Object* self_7, bool c_8, int32_t a_9) {
  int32_t arg_10{};
  float arg_11{};
  arg_10 = a_9;
  if (c_8) {
    return 1.5f;
  } else {
    arg_11 = 2.5f;
  }
  return ::BareRuby::aot::area_1(self_7, a_9, arg_11, arg_10);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_12{&main_object};
    ::BareRuby::aot::first_2(self_12, true, 1);
  }
}

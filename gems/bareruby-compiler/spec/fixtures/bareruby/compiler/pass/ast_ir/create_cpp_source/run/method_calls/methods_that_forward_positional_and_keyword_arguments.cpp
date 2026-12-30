#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t area_1(::BareRuby::aot::Object*, int32_t, int32_t, float);
int32_t area_2(::BareRuby::aot::Object*, int32_t);
int32_t forward_3(::BareRuby::aot::Object*, int32_t, int32_t, float);
int32_t all_4(::BareRuby::aot::Object*, int32_t);
int32_t area_1(::BareRuby::aot::Object* self_5, int32_t width_6, int32_t height_7, float scale_8) {
  return height_7;
}
int32_t area_2(::BareRuby::aot::Object* self_9, int32_t width_10) {
  int32_t height_11{};
  float scale_12{};
  scale_12 = 1.5f;
  height_11 = 6;
  return height_11;
}
int32_t forward_3(::BareRuby::aot::Object* self_13, int32_t width_14, int32_t forwarded_15, float scale_16) {
  return ::BareRuby::aot::area_1(self_13, width_14, forwarded_15, scale_16);
}
int32_t all_4(::BareRuby::aot::Object* self_17, int32_t forwarded_18) {
  return ::BareRuby::aot::area_2(self_17, forwarded_18);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_19{&main_object};
    ::BareRuby::aot::forward_3(self_19, 1, 2, 2.5f);
    ::BareRuby::aot::all_4(self_19, 3);
  }
}

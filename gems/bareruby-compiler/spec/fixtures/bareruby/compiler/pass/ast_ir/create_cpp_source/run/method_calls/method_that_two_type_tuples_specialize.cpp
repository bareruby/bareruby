#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t outer_1(::BareRuby::aot::Object*, int32_t);
float outer_2(::BareRuby::aot::Object*, float);
int32_t inner_3(::BareRuby::aot::Object*, int32_t);
float inner_4(::BareRuby::aot::Object*, float);
int32_t outer_1(::BareRuby::aot::Object* self_5, int32_t a_6) {
  return ::BareRuby::aot::inner_3(self_5, a_6);
}
float outer_2(::BareRuby::aot::Object* self_7, float a_8) {
  return ::BareRuby::aot::inner_4(self_7, a_8);
}
int32_t inner_3(::BareRuby::aot::Object* self_9, int32_t x_10) {
  return x_10;
}
float inner_4(::BareRuby::aot::Object* self_11, float x_12) {
  return x_12;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    int32_t p_14{};
    float q_15{};
    p_14 = ::BareRuby::aot::outer_1(self_13, 1);
    q_15 = ::BareRuby::aot::outer_2(self_13, 2.5f);
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float pick_1(::BareRuby::aot::Object*, int32_t, float);
void none_2(::BareRuby::aot::Object*);
int32_t take_3(::BareRuby::aot::Object*);
float both_4(::BareRuby::aot::Object*, int32_t, float);
float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7) {
  return b_7;
}
void none_2(::BareRuby::aot::Object* self_8) {
}
int32_t take_3(::BareRuby::aot::Object* self_9) {
  return 1;
}
float both_4(::BareRuby::aot::Object* self_10, int32_t a_11, float b_12) {
  int32_t arg_13{};
  float arg_14{};
  return (arg_13 = a_11, arg_14 = b_12, ::BareRuby::aot::pick_1(self_10, arg_13, arg_14));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_15{&main_object};
    int32_t a_16{};
    float x_17{};
    float b_18{};
    float y_19{};
    int32_t z_20{};
    float v_21{};
    int32_t arg_22{};
    float arg_23{};
    a_16 = 1;
    x_17 = (arg_22 = a_16, arg_23 = (b_18 = 2.5f), ::BareRuby::aot::pick_1(self_15, arg_22, arg_23));
    y_19 = ::BareRuby::aot::pick_1(self_15, 1, ::BareRuby::aot::pick_1(self_15, 2, 3.5f));
    z_20 = (::BareRuby::aot::none_2(self_15), ::BareRuby::aot::take_3(self_15));
    v_21 = ::BareRuby::aot::both_4(self_15, a_16, 2.5f);
  }
}

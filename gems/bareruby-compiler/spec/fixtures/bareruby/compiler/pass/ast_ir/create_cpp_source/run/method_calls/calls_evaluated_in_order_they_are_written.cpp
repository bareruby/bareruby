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
  return ::BareRuby::aot::pick_1(self_10, a_11, b_12);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    int32_t a_14{};
    float x_15{};
    float b_16{};
    float y_17{};
    int32_t z_18{};
    float v_19{};
    float arg_20{};
    a_14 = 1;
    x_15 = (arg_20 = (b_16 = 2.5f), ::BareRuby::aot::pick_1(self_13, a_14, arg_20));
    y_17 = ::BareRuby::aot::pick_1(self_13, 1, ::BareRuby::aot::pick_1(self_13, 2, 3.5f));
    z_18 = (::BareRuby::aot::none_2(self_13), ::BareRuby::aot::take_3(self_13));
    v_19 = ::BareRuby::aot::both_4(self_13, a_14, 2.5f);
  }
}

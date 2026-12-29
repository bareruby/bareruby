#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t id_1(::BareRuby::aot::Object*, int32_t);
void id_2(::BareRuby::aot::Object*);
float id_3(::BareRuby::aot::Object*, float);
int32_t area_4(::BareRuby::aot::Object*, int32_t, float, int32_t);
int32_t id_1(::BareRuby::aot::Object* self_5, int32_t n_6) {
  return n_6;
}
void id_2(::BareRuby::aot::Object* self_7) {
}
float id_3(::BareRuby::aot::Object* self_8, float n_9) {
  return n_9;
}
int32_t area_4(::BareRuby::aot::Object* self_10, int32_t width_11, float scale_12, int32_t depth_13) {
  return depth_13;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_14{&main_object};
    int32_t arg_15{};
    int32_t arg_16{};
    float arg_17{};
    ::BareRuby::aot::area_4(self_14, 2, 1.5f, 3);
    (arg_15 = ::BareRuby::aot::id_1(self_14, 4), ::BareRuby::aot::id_2(self_14), arg_16 = ::BareRuby::aot::id_1(self_14, 5), arg_17 = ::BareRuby::aot::id_3(self_14, 2.5f), ::BareRuby::aot::area_4(self_14, arg_15, arg_17, arg_16));
  }
}

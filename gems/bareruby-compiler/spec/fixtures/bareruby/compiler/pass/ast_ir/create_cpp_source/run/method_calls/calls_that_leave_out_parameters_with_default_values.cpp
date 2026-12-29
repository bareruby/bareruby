#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t id_1(::BareRuby::aot::Object*, int32_t);
void id_2(::BareRuby::aot::Object*);
int32_t area_3(::BareRuby::aot::Object*, int32_t, float);
int32_t area_4(::BareRuby::aot::Object*, int32_t, int32_t, float, int32_t);
int32_t middle_5(::BareRuby::aot::Object*, int32_t, int32_t);
void last_6(::BareRuby::aot::Object*);
void last_7(::BareRuby::aot::Object*, int32_t);
int32_t last_8(::BareRuby::aot::Object*, int32_t);
int32_t id_1(::BareRuby::aot::Object* self_9, int32_t n_10) {
  return n_10;
}
void id_2(::BareRuby::aot::Object* self_11) {
}
int32_t area_3(::BareRuby::aot::Object* self_12, int32_t width_13, float scale_14) {
  int32_t height_15{};
  int32_t depth_16{};
  height_15 = ::BareRuby::aot::id_1(self_12, width_13);
  depth_16 = height_15;
  return depth_16;
}
int32_t area_4(::BareRuby::aot::Object* self_17, int32_t width_18, int32_t height_19, float scale_20, int32_t depth_21) {
  return depth_21;
}
int32_t middle_5(::BareRuby::aot::Object* self_22, int32_t a_23, int32_t c_24) {
  int32_t b_25{};
  b_25 = 5;
  return b_25;
}
void last_6(::BareRuby::aot::Object* self_26) {
  ::BareRuby::aot::id_2(self_26);
}
void last_7(::BareRuby::aot::Object* self_27, int32_t m_28) {
}
int32_t last_8(::BareRuby::aot::Object* self_29, int32_t n_30) {
  int32_t m_31{};
  m_31 = ::BareRuby::aot::id_1(self_29, n_30);
  return n_30;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_32{&main_object};
    ::BareRuby::aot::area_3(self_32, 2, 1.5f);
    ::BareRuby::aot::area_4(self_32, 2, 3, 1.5f, 4);
    ::BareRuby::aot::middle_5(self_32, 6, 7);
    ::BareRuby::aot::last_6(self_32);
    ::BareRuby::aot::last_7(self_32, 8);
    ::BareRuby::aot::last_8(self_32, 9);
  }
}

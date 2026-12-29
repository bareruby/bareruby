#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t tag_1(int32_t);
int32_t tag_2(int32_t, int32_t);
int32_t tag_3(int32_t);
int32_t tag_4(int32_t);
int32_t tag_5(int32_t, int32_t);
int32_t tag_6(int32_t);
int32_t tag_7(int32_t, int32_t);
int32_t tag_8(int32_t);
int32_t tag_1(int32_t n_9) {
  return n_9;
}
int32_t tag_2(int32_t self_10, int32_t n_11) {
  return n_11;
}
int32_t tag_3(int32_t n_12) {
  return n_12;
}
int32_t tag_4(int32_t n_13) {
  return ::BareRuby::aot::tag_1(2);
}
int32_t tag_5(int32_t self_14, int32_t n_15) {
  return ::BareRuby::aot::tag_2(self_14, 2);
}
int32_t tag_6(int32_t n_16) {
  return ::BareRuby::aot::tag_4(n_16);
}
int32_t tag_7(int32_t self_17, int32_t n_18) {
  return ::BareRuby::aot::tag_5(self_17, n_18);
}
int32_t tag_8(int32_t n_19) {
  return ::BareRuby::aot::tag_3(n_19);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    int32_t a_21{};
    int32_t b_22{};
    int32_t c_23{};
    a_21 = ::BareRuby::aot::tag_6(1);
    b_22 = ::BareRuby::aot::tag_7(3, 4);
    c_23 = ::BareRuby::aot::tag_8(5);
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t me_1(int32_t);
int32_t pick_2(int32_t, int32_t);
int32_t again_3(int32_t);
float me_4(float);
bool none_p_5();
int32_t me_1(int32_t self_6) {
  return self_6;
}
int32_t pick_2(int32_t self_7, int32_t n_8) {
  return n_8;
}
int32_t again_3(int32_t self_9) {
  return ::BareRuby::aot::pick_2(self_9, ::BareRuby::aot::me_1(self_9));
}
float me_4(float self_10) {
  return self_10;
}
bool none_p_5() {
  return true;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    int32_t a_12{};
    int32_t b_13{};
    float c_14{};
    bool d_15{};
    a_12 = ::BareRuby::aot::me_1(5);
    b_13 = ::BareRuby::aot::again_3(a_12);
    c_14 = ::BareRuby::aot::me_4(2.5f);
    d_15 = ::BareRuby::aot::none_p_5();
  }
}

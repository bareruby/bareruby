#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float pick_1(::BareRuby::aot::Object*, int32_t);
float pick_1(::BareRuby::aot::Object* self_2, int32_t n_3) {
  n_3;
  return 2.5f;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    int32_t a_5{};
    float b_6{};
    float c_7{};
    float d_8{};
    1;
    a_5 = 2;
    b_6 = (c_7 = (a_5 = 3, 4.5f));
    d_8 = ::BareRuby::aot::pick_1(self_4, (a_5 = (c_7, 5)));
  }
}

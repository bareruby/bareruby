#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float ret_1(::BareRuby::aot::Object*, float);
void ret0_2(::BareRuby::aot::Object*);
float ret_1(::BareRuby::aot::Object* self_3, float a_4) {
  return a_4;
}
void ret0_2(::BareRuby::aot::Object* self_5) {
  return;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_6{&main_object};
    float s_7{};
    s_7 = ::BareRuby::aot::ret_1(self_6, 1.5f);
    ::BareRuby::aot::ret0_2(self_6);
  }
}

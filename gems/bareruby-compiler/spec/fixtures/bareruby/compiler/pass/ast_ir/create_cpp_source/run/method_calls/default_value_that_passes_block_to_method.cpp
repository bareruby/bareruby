#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t d_1(::BareRuby::aot::Object*);
int32_t d_1(::BareRuby::aot::Object* self_2) {
  int32_t x_3{};
  ::BareRuby::aot::Object* self_4{};
  {
    self_4 = self_2;
    {
      x_3 = 1;
    }
  }
  return x_3;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_5{&main_object};
    ::BareRuby::aot::d_1(self_5);
  }
}

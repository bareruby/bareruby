#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t check_1(::BareRuby::aot::Object*, bool);
int32_t check_1(::BareRuby::aot::Object* self_2, bool c_3) {
  if (c_3) {
    return 1;
  }
  if (c_3) {
    2;
  } else if (c_3) {
    3;
  } else {
    4;
  }
  return 5;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    bool t_5{};
    int32_t x_6{};
    t_5 = true;
    x_6 = ::BareRuby::aot::check_1(self_4, t_5);
    if (t_5) {
      x_6 = 6;
    }
  }
}

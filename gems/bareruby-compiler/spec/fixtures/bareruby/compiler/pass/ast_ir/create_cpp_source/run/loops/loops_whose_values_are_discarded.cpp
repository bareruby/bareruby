#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
int32_t outer_2(::BareRuby::aot::Object*, bool, bool);
bool flag_1(::BareRuby::aot::Object* self_3, bool b_4) {
  return b_4;
}
int32_t outer_2(::BareRuby::aot::Object* self_5, bool c_6, bool d_7) {
  while (c_6) {
    while (!(d_7)) {
      d_7 = ::BareRuby::aot::flag_1(self_5, c_6);
      if (d_7) {
        ::BareRuby::aot::flag_1(self_5, d_7);
        continue;
      }
      break;
    }
    if (d_7) {
      c_6 = false;
    } else {
      c_6 = ::BareRuby::aot::flag_1(self_5, c_6);
    }
  }
  return 2;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_8{&main_object};
    bool t_9{};
    ::BareRuby::aot::outer_2(self_8, true, false);
    while ((t_9 = false, t_9)) {
      ::BareRuby::aot::flag_1(self_8, true);
    }
  }
}

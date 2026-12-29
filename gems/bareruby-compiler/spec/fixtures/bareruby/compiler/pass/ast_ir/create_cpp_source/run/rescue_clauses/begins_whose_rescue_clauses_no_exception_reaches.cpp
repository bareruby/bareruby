#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t same_1(::BareRuby::aot::Object*, int32_t);
int32_t pick_2(::BareRuby::aot::Object*, bool);
int32_t same_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
  return n_4;
}
int32_t pick_2(::BareRuby::aot::Object* self_5, bool c_6) {
  {
    if (c_6) {
      return 1;
    }
    return 2;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_7{&main_object};
    int32_t a_8{};
    int32_t b_9{};
    int32_t e_10{};
    float c_11{};
    int32_t d_12{};
    int32_t f_13{};
    int32_t arg_14{};
    {
      b_9 = 3;
      a_8 = b_9;
    }
    {
      ::BareRuby::aot::same_1(self_7, 5);
      c_11 = 7.5f;
    }
    {
      {
        arg_14 = 8;
      }
    }
    d_12 = ::BareRuby::aot::same_1(self_7, arg_14);
    e_10 = ::BareRuby::aot::pick_2(self_7, true);
    f_13 = ::BareRuby::aot::pick_2(self_7, false);
  }
}

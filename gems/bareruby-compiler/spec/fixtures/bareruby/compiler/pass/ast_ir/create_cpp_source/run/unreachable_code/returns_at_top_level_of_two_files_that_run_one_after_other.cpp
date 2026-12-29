#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool yes_1(::BareRuby::aot::Object*, bool);
int32_t take_2(::BareRuby::aot::Object*, int32_t);
bool yes_1(::BareRuby::aot::Object* self_3, bool c_4) {
  return c_4;
}
int32_t take_2(::BareRuby::aot::Object* self_5, int32_t n_6) {
  return n_6;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_7{&main_object};
    int32_t x_8{};
    x_8 = 1;
    goto end_1;
  }
  end_1:;
  {
    ::BareRuby::aot::Object* self_9{&main_object};
    int32_t a_10{};
    int32_t b_11{};
    ::BareRuby::aot::Object* self_12{};
    a_10 = 1;
    if (::BareRuby::aot::yes_1(self_9, false)) {
      goto end_2;
    }
    while (::BareRuby::aot::yes_1(self_9, false)) {
      ::BareRuby::aot::take_2(self_9, 2);
      goto end_2;
    }
    {
      self_12 = self_9;
      {
        if (::BareRuby::aot::yes_1(self_9, false)) {
          goto end_2;
        }
      }
    }
    b_11 = 3;
    ::BareRuby::aot::take_2(self_9, 4);
    goto end_2;
  }
  end_2:;
}

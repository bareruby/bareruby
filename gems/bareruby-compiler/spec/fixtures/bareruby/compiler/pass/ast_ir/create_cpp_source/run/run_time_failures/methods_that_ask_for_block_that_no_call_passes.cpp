#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t ternary_1(::BareRuby::aot::Object*, int32_t);
bool both_2(::BareRuby::aot::Object*, int32_t);
bool either_3(::BareRuby::aot::Object*, bool);
int32_t guard_4(::BareRuby::aot::Object*, int32_t);
int32_t repeat_5(::BareRuby::aot::Object*, int32_t);
int32_t ternary_1(::BareRuby::aot::Object* self_6, int32_t n_7) {
  return n_7;
}
bool both_2(::BareRuby::aot::Object* self_8, int32_t n_9) {
  return false;
}
bool either_3(::BareRuby::aot::Object* self_10, bool c_11) {
  if (false) {
    return true;
  } else {
    return c_11;
  }
}
int32_t guard_4(::BareRuby::aot::Object* self_12, int32_t n_13) {
  return n_13;
}
int32_t repeat_5(::BareRuby::aot::Object* self_14, int32_t n_15) {
  return n_15;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_16{&main_object};
    int32_t a_17{};
    bool b_18{};
    bool c_19{};
    int32_t d_20{};
    int32_t e_21{};
    bool f_22{};
    a_17 = ::BareRuby::aot::ternary_1(self_16, 1);
    b_18 = ::BareRuby::aot::both_2(self_16, 2);
    c_19 = ::BareRuby::aot::either_3(self_16, true);
    d_20 = ::BareRuby::aot::guard_4(self_16, 3);
    e_21 = ::BareRuby::aot::repeat_5(self_16, 4);
    f_22 = false;
  }
}

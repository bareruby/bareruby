#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t take_1(::BareRuby::aot::Object*, int32_t);
int32_t back_2(::BareRuby::aot::Object*, bool);
int32_t take_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
  return n_4;
}
int32_t back_2(::BareRuby::aot::Object* self_5, bool c_6) {
  int32_t arg_7{};
  if (c_6) {
    return 3;
  } else {
    arg_7 = 4;
  }
  return ::BareRuby::aot::take_1(self_5, arg_7);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_8{&main_object};
    ::BareRuby::aot::back_2(self_8, true);
  }
}

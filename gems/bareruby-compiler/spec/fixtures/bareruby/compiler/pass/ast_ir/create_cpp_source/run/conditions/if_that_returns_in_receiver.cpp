#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t take_1(::BareRuby::aot::Object*, int32_t);
int32_t call_on_2(::BareRuby::aot::Object*, bool, int32_t);
int32_t take_1(::BareRuby::aot::Object* self_3, int32_t n_4) {
  return n_4;
}
int32_t call_on_2(::BareRuby::aot::Object* self_5, bool c_6, int32_t a_7) {
  ::BareRuby::aot::Object* arg_8{};
  if (c_6) {
    return 1;
  } else {
    arg_8 = self_5;
  }
  return ::BareRuby::aot::take_1(arg_8, a_7);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_9{&main_object};
    ::BareRuby::aot::call_on_2(self_9, true, 1);
  }
}

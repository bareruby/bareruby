#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t pick_1(::BareRuby::aot::Object*, bool);
int32_t early_2(::BareRuby::aot::Object*, int32_t);
int32_t loops_3(::BareRuby::aot::Object*, bool);
int32_t choose_4(::BareRuby::aot::Object*, bool);
int32_t pick_1(::BareRuby::aot::Object* self_5, bool c_6) {
  if (c_6) {
    return 1;
  } else {
    return 2;
  }
}
int32_t early_2(::BareRuby::aot::Object* self_7, int32_t n_8) {
  return n_8;
}
int32_t loops_3(::BareRuby::aot::Object* self_9, bool c_10) {
  while (c_10) {
    break;
  }
  while (!(c_10)) {
    c_10 = true;
    continue;
  }
  return 3;
}
int32_t choose_4(::BareRuby::aot::Object* self_11, bool c_12) {
  if (c_12) {
    return 1;
  } else {
    return 2;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    ::BareRuby::aot::pick_1(self_13, true);
    ::BareRuby::aot::early_2(self_13, 4);
    ::BareRuby::aot::loops_3(self_13, true);
    ::BareRuby::aot::choose_4(self_13, true);
  }
}

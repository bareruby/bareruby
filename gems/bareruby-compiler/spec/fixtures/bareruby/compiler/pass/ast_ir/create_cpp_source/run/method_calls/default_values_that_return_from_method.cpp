#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t id_1(::BareRuby::aot::Object*, int32_t);
int32_t early_2(::BareRuby::aot::Object*, bool);
int32_t early_3(::BareRuby::aot::Object*, bool, int32_t);
int32_t nested_4(::BareRuby::aot::Object*, bool);
int32_t id_1(::BareRuby::aot::Object* self_5, int32_t n_6) {
  return n_6;
}
int32_t early_2(::BareRuby::aot::Object* self_7, bool c_8) {
  int32_t n_9{};
  if (c_8) {
    return 7;
  }
  n_9 = 3;
  return n_9;
}
int32_t early_3(::BareRuby::aot::Object* self_10, bool c_11, int32_t n_12) {
  return n_12;
}
int32_t nested_4(::BareRuby::aot::Object* self_13, bool c_14) {
  int32_t n_15{};
  int32_t arg_16{};
  if (c_14) {
    return 8;
  } else {
    arg_16 = 4;
  }
  n_15 = ::BareRuby::aot::id_1(self_13, arg_16);
  return n_15;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_17{&main_object};
    ::BareRuby::aot::early_2(self_17, true);
    ::BareRuby::aot::early_3(self_17, true, 1);
    ::BareRuby::aot::nested_4(self_17, false);
  }
}

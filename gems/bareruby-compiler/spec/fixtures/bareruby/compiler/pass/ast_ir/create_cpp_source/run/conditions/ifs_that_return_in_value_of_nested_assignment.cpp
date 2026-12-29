#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t take_1(::BareRuby::aot::Object*, int32_t);
int32_t nest_2(::BareRuby::aot::Object*, bool);
int32_t pass_3(::BareRuby::aot::Object*, bool);
int32_t take_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
  return n_5;
}
int32_t nest_2(::BareRuby::aot::Object* self_6, bool c_7) {
  ::BareRuby::Nilable<int32_t> y_8{};
  int32_t x_9{};
  y_8 = ::BareRuby::Nilable<int32_t>{};
  if (c_7) {
    return 4;
  } else {
    y_8 = ::BareRuby::Nilable<int32_t>{true, 5};
  }
  x_9 = y_8.value;
  return x_9;
}
int32_t pass_3(::BareRuby::aot::Object* self_10, bool c_11) {
  int32_t z_12{};
  int32_t arg_13{};
  if (c_11) {
    return 6;
  } else {
    z_12 = 7;
  }
  arg_13 = z_12;
  return ::BareRuby::aot::take_1(self_10, arg_13);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::aot::nest_2(self_14, true);
    ::BareRuby::aot::pass_3(self_14, true);
  }
}

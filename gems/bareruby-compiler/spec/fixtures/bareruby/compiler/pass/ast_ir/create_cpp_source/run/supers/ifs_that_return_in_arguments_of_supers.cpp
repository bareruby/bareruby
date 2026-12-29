#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t pick_1(bool, int32_t);
bool pick_2(int32_t, bool);
int32_t pick_3(bool, bool);
::BareRuby::Nilable<int32_t> stop_4(int32_t);
int32_t pick_1(bool a_5, int32_t b_6) {
  return b_6;
}
bool pick_2(int32_t a_7, bool b_8) {
  return b_8;
}
int32_t pick_3(bool a_9, bool b_10) {
  bool x_11{};
  bool arg_12{};
  int32_t arg_13{};
  int32_t arg_14{};
  arg_12 = a_9;
  if (b_10) {
    return 4;
  } else {
    arg_13 = 3;
  }
  ::BareRuby::aot::pick_1(arg_12, arg_13);
  if (a_9) {
    return 5;
  } else {
    arg_14 = 6;
  }
  x_11 = ::BareRuby::aot::pick_2(arg_14, b_10);
  if (x_11) {
    return 1;
  } else {
    return 2;
  }
}
::BareRuby::Nilable<int32_t> stop_4(int32_t n_15) {
  {
    return ::BareRuby::Nilable<int32_t>{true, n_15};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_16{&main_object};
    int32_t y_17{};
    ::BareRuby::Nilable<int32_t> z_18{};
    y_17 = ::BareRuby::aot::pick_3(false, true);
    z_18 = ::BareRuby::aot::stop_4(7);
  }
}

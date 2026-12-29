#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> pick_1(::BareRuby::aot::Object*, bool);
int32_t grade_2(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> pick_1(::BareRuby::aot::Object* self_3, bool c_4) {
  if (c_4) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t grade_2(::BareRuby::aot::Object* self_5, bool c_6) {
  int32_t x_7{};
  if (c_6) {
    return 1;
  } else {
    x_7 = 2;
  }
  if (c_6) {
    return x_7;
  } else {
    return 3;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_8{&main_object};
    bool t_9{};
    ::BareRuby::Nilable<int32_t> a_10{};
    float b_11{};
    ::BareRuby::Nilable<int32_t> n_12{};
    int32_t g_13{};
    t_9 = true;
    if (t_9) {
      a_10 = ::BareRuby::Nilable<int32_t>{true, 1};
    } else {
      a_10 = ::BareRuby::Nilable<int32_t>{};
    }
    if (t_9) {
      b_11 = 2.5f;
    } else {
      b_11 = 3.5f;
    }
    n_12 = ::BareRuby::aot::pick_1(self_8, t_9);
    g_13 = ::BareRuby::aot::grade_2(self_8, t_9);
  }
}

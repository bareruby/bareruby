#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> j_3{};
int32_t pass_1(::BareRuby::aot::Object*, int32_t);
int32_t make_2();
int32_t pass_1(::BareRuby::aot::Object* self_4, int32_t k_5) {
  return k_5;
}
int32_t make_2() {
  return 4;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_6{&main_object};
    int32_t a_7{};
    float b_8{};
    bool c_9{};
    int32_t d_10{};
    int32_t e_11{};
    int32_t g_12{};
    int32_t h_13{};
    int32_t arg_15{};
    bool value_16{};
    {
      a_7 = 3;
    }
    {
      b_8 = 2.5f;
    }
    {
      c_9 = true;
    }
    {
      int32_t f_14{};
      f_14 = ::BareRuby::aot::make_2();
      e_11 = f_14;
    }
    d_10 = e_11;
    {
      arg_15 = 5;
    }
    g_12 = ::BareRuby::aot::pass_1(self_6, arg_15);
    {
      value_16 = true;
    }
    if (value_16) {
      h_13 = 1;
    } else {
      h_13 = 2;
    }
    ::BareRuby::aot::j_3 = ::BareRuby::Nilable<int32_t>{true, 6};
    {
      ::BareRuby::aot::j_3 = ::BareRuby::Nilable<int32_t>{};
    }
  }
}

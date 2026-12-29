#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> count_3{};
uint8_t flag_4{2};
bool kind_5{};
::BareRuby::Nilable<float> rate_6{};
int32_t bump_1(::BareRuby::aot::Object*, int32_t);
int32_t add_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, int32_t);
int32_t bump_1(::BareRuby::aot::Object* self_7, int32_t n_8) {
  return (count_3 = ::BareRuby::Nilable<int32_t>{true, n_8}).value;
}
int32_t add_2(::BareRuby::aot::Object* self_9, ::BareRuby::Nilable<int32_t> a_10, int32_t b_11) {
  return b_11;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_12{&main_object};
    ::BareRuby::Nilable<int32_t> a_13{};
    float b_14{};
    int32_t d_15{};
    int32_t e_16{};
    bool f_17{};
    bool g_18{};
    ::BareRuby::Nilable<int32_t> arg_19{};
    int32_t arg_20{};
    ::BareRuby::aot::count_3 = ::BareRuby::Nilable<int32_t>{true, 1};
    {
      ::BareRuby::aot::flag_4 = static_cast<uint8_t>(true);
      ::BareRuby::aot::kind_5 = true;
    }
    a_13 = ::BareRuby::aot::count_3;
    b_14 = (::BareRuby::aot::rate_6 = ::BareRuby::Nilable<float>{true, 2.5f}).value;
    d_15 = (arg_19 = ::BareRuby::aot::count_3, arg_20 = ::BareRuby::aot::bump_1(self_12, 4), ::BareRuby::aot::add_2(self_12, arg_19, arg_20));
    if (::BareRuby::aot::count_3.present) {
      e_16 = 1;
    } else {
      e_16 = 2;
    }
    if (::BareRuby::aot::kind_5) {
      f_17 = true;
    } else {
      f_17 = false;
    }
    if (::BareRuby::aot::flag_4 == 1) {
      g_18 = true;
    } else {
      g_18 = false;
    }
  }
}

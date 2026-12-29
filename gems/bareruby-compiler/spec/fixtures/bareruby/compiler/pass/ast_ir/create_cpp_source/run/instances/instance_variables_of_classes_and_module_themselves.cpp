#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> count_6{};
uint8_t flag_7{2};
::BareRuby::Nilable<float> count_8{};
bool kind_9{};
::BareRuby::Nilable<int32_t> count_1();
int32_t add_2(int32_t);
void unset_3();
::BareRuby::Nilable<float> count_4();
bool kind_p_5();
::BareRuby::Nilable<int32_t> count_1() {
  return count_6;
}
int32_t add_2(int32_t n_10) {
  return (count_6 = ::BareRuby::Nilable<int32_t>{true, n_10}).value;
}
void unset_3() {
}
::BareRuby::Nilable<float> count_4() {
  return count_8;
}
bool kind_p_5() {
  if (kind_9) {
    return true;
  } else {
    return false;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    ::BareRuby::Nilable<int32_t> a_12{};
    int32_t b_13{};
    ::BareRuby::Nilable<float> c_14{};
    bool e_15{};
    ::BareRuby::Nilable<int32_t> f_16{};
    {
      ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 1};
      ::BareRuby::aot::flag_7 = static_cast<uint8_t>(true);
    }
    {
      ::BareRuby::aot::count_8 = ::BareRuby::Nilable<float>{true, 2.5f};
    }
    {
      ::BareRuby::aot::kind_9 = true;
    }
    a_12 = ::BareRuby::aot::count_1();
    b_13 = ::BareRuby::aot::add_2(4);
    c_14 = ::BareRuby::aot::count_4();
    ::BareRuby::aot::unset_3();
    e_15 = ::BareRuby::aot::kind_p_5();
    f_16 = ::BareRuby::aot::count_1();
  }
}

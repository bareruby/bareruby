#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> find_1(bool);
void none_2(bool);
bool flag_3(bool);
::BareRuby::Nilable<int32_t> find_4(bool);
bool none_5(bool);
bool flag_6(bool);
::BareRuby::Nilable<int32_t> find_1(bool c_7) {
  if (c_7) {
    return ::BareRuby::Nilable<int32_t>{true, 4};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
void none_2(bool c_8) {
}
bool flag_3(bool c_9) {
  return c_9;
}
::BareRuby::Nilable<int32_t> find_4(bool c_10) {
  ::BareRuby::Nilable<int32_t> x_11{};
  x_11 = ::BareRuby::aot::find_1(c_10);
  if (x_11.present) {
    {
      {
        ::BareRuby::aot::find_1(true);
      }
    }
  }
  {
    {
      x_11 = ::BareRuby::aot::find_1(true);
    }
  }
  return x_11;
}
bool none_5(bool c_12) {
  ::BareRuby::aot::none_2(c_12);
  ::BareRuby::aot::none_2(c_12);
  return c_12;
}
bool flag_6(bool c_13) {
  while (::BareRuby::aot::flag_3(c_13)) {
    c_13 = false;
  }
  if (::BareRuby::aot::flag_3(c_13)) {
    return ::BareRuby::aot::flag_3(true);
  } else {
    return false;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::Nilable<int32_t> a_15{};
    bool b_16{};
    bool d_17{};
    a_15 = ::BareRuby::aot::find_4(false);
    b_16 = ::BareRuby::aot::none_5(true);
    d_17 = ::BareRuby::aot::flag_6(true);
  }
}

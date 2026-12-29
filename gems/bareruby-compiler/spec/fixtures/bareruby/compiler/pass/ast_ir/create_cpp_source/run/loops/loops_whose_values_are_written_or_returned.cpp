#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> assigned_2(::BareRuby::aot::Object*, bool);
uint8_t returned_3(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<float> last_4(::BareRuby::aot::Object*, bool);
void ended_5(::BareRuby::aot::Object*, bool);
bool flag_1(::BareRuby::aot::Object* self_6, bool b_7) {
  return b_7;
}
::BareRuby::Nilable<int32_t> assigned_2(::BareRuby::aot::Object* self_8, bool c_9) {
  ::BareRuby::Nilable<int32_t> x_10{};
  while (true) {
    if (!(c_9)) {
      x_10 = ::BareRuby::Nilable<int32_t>{};
      break;
    }
    if (::BareRuby::aot::flag_1(self_8, c_9)) {
      x_10 = ::BareRuby::Nilable<int32_t>{true, 5};
      break;
    }
    c_9 = false;
  }
  return x_10;
}
uint8_t returned_3(::BareRuby::aot::Object* self_11, bool c_12) {
  while (true) {
    if (c_12) {
      return 2;
    }
    return static_cast<uint8_t>(true);
  }
}
::BareRuby::Nilable<float> last_4(::BareRuby::aot::Object* self_13, bool c_14) {
  while (true) {
    if (c_14) {
      return ::BareRuby::Nilable<float>{};
    }
    c_14 = ::BareRuby::aot::flag_1(self_13, true);
    if (c_14) {
      return ::BareRuby::Nilable<float>{true, 2.5f};
    }
    return ::BareRuby::Nilable<float>{};
  }
}
void ended_5(::BareRuby::aot::Object* self_15, bool c_16) {
  while (c_16) {
    c_16 = false;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_17{&main_object};
    ::BareRuby::aot::assigned_2(self_17, true);
    ::BareRuby::aot::returned_3(self_17, false);
    ::BareRuby::aot::last_4(self_17, false);
    ::BareRuby::aot::ended_5(self_17, true);
  }
}

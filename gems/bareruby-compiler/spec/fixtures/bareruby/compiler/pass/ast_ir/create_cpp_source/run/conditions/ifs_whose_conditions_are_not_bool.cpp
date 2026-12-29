#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
uint8_t tri_2(::BareRuby::aot::Object*, bool);
void none_3(::BareRuby::aot::Object*);
int32_t one_4(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_5, bool c_6) {
  if (c_6) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
uint8_t tri_2(::BareRuby::aot::Object* self_7, bool c_8) {
  if (c_8) {
    return static_cast<uint8_t>(true);
  } else {
    return 2;
  }
}
void none_3(::BareRuby::aot::Object* self_9) {
}
int32_t one_4(::BareRuby::aot::Object* self_10) {
  return 1;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    bool t_12{};
    int32_t x_13{};
    ::BareRuby::Nilable<int32_t> m_14{};
    t_12 = true;
    x_13 = 0;
    m_14 = ::BareRuby::aot::maybe_1(self_11, t_12);
    if ((::BareRuby::aot::tri_2(self_11, t_12)) == 1) {
      x_13 = 1;
    }
    if (m_14.present) {
      x_13 = 2;
    }
    ::BareRuby::aot::none_3(self_11);
    x_13 = 5;
    ::BareRuby::aot::one_4(self_11);
    x_13 = 6;
    if ((::BareRuby::aot::one_4(self_11), (::BareRuby::aot::tri_2(self_11, t_12)) == 1)) {
      x_13 = 7;
    }
  }
}

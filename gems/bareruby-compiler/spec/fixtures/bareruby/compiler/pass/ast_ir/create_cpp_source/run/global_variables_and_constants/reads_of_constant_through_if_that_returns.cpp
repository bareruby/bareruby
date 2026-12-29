#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t RATE_2{};
bool RATE_2_initialized{};
int32_t rate_1(::BareRuby::aot::Object*, bool);
int32_t rate_1(::BareRuby::aot::Object* self_3, bool c_4) {
  int32_t x_5{};
  if (c_4) {
    return 1;
  } else {
  }
  x_5 = (RATE_2_initialized ? RATE_2 : (std::terminate(), int32_t{}));
  return x_5;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_6{&main_object};
    int32_t a_7{};
    int32_t b_8{};
    {
      ::BareRuby::aot::RATE_2 = 2;
      ::BareRuby::aot::RATE_2_initialized = true;
    }
    a_7 = ::BareRuby::aot::rate_1(self_6, true);
    b_8 = ::BareRuby::aot::rate_1(self_6, false);
  }
}

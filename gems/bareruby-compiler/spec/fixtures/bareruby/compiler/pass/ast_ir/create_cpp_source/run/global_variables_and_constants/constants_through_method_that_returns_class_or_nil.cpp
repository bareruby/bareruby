#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t A_2{};
bool A_2_initialized{};
int32_t B_3{};
bool B_3_initialized{};
bool foo_1(::BareRuby::aot::Object*, bool);
bool foo_1(::BareRuby::aot::Object* self_4, bool c_5) {
  if (c_5) {
    return true;
  } else {
    return false;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_6{&main_object};
    int32_t a_7{};
    int32_t b_8{};
    {
      ::BareRuby::aot::A_2 = 1;
      ::BareRuby::aot::A_2_initialized = true;
    }
    a_7 = (::BareRuby::aot::foo_1(self_6, true), (::BareRuby::aot::A_2_initialized ? ::BareRuby::aot::A_2 : (std::terminate(), int32_t{})));
    ::BareRuby::aot::foo_1(self_6, true);
    ::BareRuby::aot::B_3 = 2;
    ::BareRuby::aot::B_3_initialized = true;
    b_8 = (::BareRuby::aot::B_3_initialized ? ::BareRuby::aot::B_3 : (std::terminate(), int32_t{}));
  }
}

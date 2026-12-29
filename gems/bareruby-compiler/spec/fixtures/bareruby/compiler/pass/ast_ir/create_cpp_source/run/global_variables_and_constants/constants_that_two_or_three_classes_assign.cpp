#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t LIMIT_4{};
bool LIMIT_4_initialized{};
bool RATE_5_initialized{};
int32_t LIMIT_6{};
bool LIMIT_6_initialized{};
int32_t LIMIT_7{};
bool LIMIT_7_initialized{};
float RATE_8{};
bool RATE_8_initialized{};
bool Engine_9_initialized{};
int32_t limit_1();
::BareRuby::Nilable<float> rate_2();
bool engine_3();
int32_t limit_1() {
  return (LIMIT_7_initialized ? LIMIT_7 : (LIMIT_6_initialized ? LIMIT_6 : (LIMIT_4_initialized ? LIMIT_4 : (std::terminate(), int32_t{}))));
}
::BareRuby::Nilable<float> rate_2() {
  return (RATE_8_initialized ? ::BareRuby::Nilable<float>{true, RATE_8} : (RATE_5_initialized ? ::BareRuby::Nilable<float>{} : (std::terminate(), ::BareRuby::Nilable<float>{})));
}
bool engine_3() {
  return (Engine_9_initialized ? false : true);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_10{&main_object};
    int32_t b_11{};
    ::BareRuby::Nilable<float> c_12{};
    bool d_13{};
    int32_t e_14{};
    int32_t f_15{};
    ::BareRuby::aot::LIMIT_4 = 10;
    ::BareRuby::aot::LIMIT_4_initialized = true;
    ::BareRuby::aot::RATE_5_initialized = true;
    {
      ::BareRuby::aot::LIMIT_6 = 20;
      ::BareRuby::aot::LIMIT_6_initialized = true;
    }
    {
      int32_t a_16{};
      a_16 = ::BareRuby::aot::limit_1();
      ::BareRuby::aot::LIMIT_7 = 30;
      ::BareRuby::aot::LIMIT_7_initialized = true;
      ::BareRuby::aot::RATE_8 = 2.5f;
      ::BareRuby::aot::RATE_8_initialized = true;
      ::BareRuby::aot::Engine_9_initialized = true;
    }
    b_11 = ::BareRuby::aot::limit_1();
    c_12 = ::BareRuby::aot::rate_2();
    d_13 = ::BareRuby::aot::engine_3();
    e_14 = (::BareRuby::aot::LIMIT_7_initialized ? ::BareRuby::aot::LIMIT_7 : (::BareRuby::aot::LIMIT_6_initialized ? ::BareRuby::aot::LIMIT_6 : (std::terminate(), int32_t{})));
    if ((::BareRuby::aot::rate_2()).present) {
      f_15 = 1;
    } else {
      f_15 = 2;
    }
  }
}

#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t LIMIT_5{};
bool LIMIT_5_initialized{};
float RATE_6{};
bool RATE_6_initialized{};
int32_t SIZE_7{};
bool SIZE_7_initialized{};
int32_t DEPTH_8{};
bool DEPTH_8_initialized{};
int32_t TOP_9{};
bool TOP_9_initialized{};
int32_t WIDTH_10{};
bool WIDTH_10_initialized{};
bool NONE_11_initialized{};
bool K_12_initialized{};
int32_t LAST_13{};
bool LAST_13_initialized{};
bool K2_14_initialized{};
float rate_1();
int32_t size_2();
void config_3(::BareRuby::aot::Object*);
int32_t add_4(::BareRuby::aot::Object*, int32_t, int32_t);
float rate_1() {
  return (RATE_6_initialized ? RATE_6 : (std::terminate(), float{}));
}
int32_t size_2() {
  return (SIZE_7_initialized ? SIZE_7 : (std::terminate(), int32_t{}));
}
void config_3(::BareRuby::aot::Object* self_15) {
}
int32_t add_4(::BareRuby::aot::Object* self_16, int32_t a_17, int32_t b_18) {
  return b_18;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_19{&main_object};
    float a_20{};
    int32_t b_21{};
    int32_t c_22{};
    int32_t d_23{};
    int32_t e_24{};
    int32_t f_25{};
    float g_26{};
    int32_t h_27{};
    int32_t i_28{};
    int32_t arg_29{};
    int32_t arg_30{};
    ::BareRuby::aot::LIMIT_5 = 10;
    ::BareRuby::aot::LIMIT_5_initialized = true;
    {
      ::BareRuby::aot::RATE_6 = 2.5f;
      ::BareRuby::aot::RATE_6_initialized = true;
      {
        ::BareRuby::aot::SIZE_7 = 3;
        ::BareRuby::aot::SIZE_7_initialized = true;
      }
    }
    ::BareRuby::aot::DEPTH_8 = 4;
    ::BareRuby::aot::DEPTH_8_initialized = true;
    ::BareRuby::aot::TOP_9 = 5;
    ::BareRuby::aot::TOP_9_initialized = true;
    ::BareRuby::aot::config_3(self_19);
    ::BareRuby::aot::WIDTH_10 = 6;
    ::BareRuby::aot::WIDTH_10_initialized = true;
    ::BareRuby::aot::NONE_11_initialized = true;
    ::BareRuby::aot::K_12_initialized = true;
    a_20 = ::BareRuby::aot::rate_1();
    b_21 = ::BareRuby::aot::size_2();
    c_22 = ((::BareRuby::aot::K_12_initialized ? static_cast<void>(0) : std::terminate()), (::BareRuby::aot::DEPTH_8_initialized ? ::BareRuby::aot::DEPTH_8 : (std::terminate(), int32_t{})));
    d_23 = (::BareRuby::aot::TOP_9_initialized ? ::BareRuby::aot::TOP_9 : (std::terminate(), int32_t{}));
    e_24 = (::BareRuby::aot::config_3(self_19), (::BareRuby::aot::WIDTH_10_initialized ? ::BareRuby::aot::WIDTH_10 : (std::terminate(), int32_t{})));
    f_25 = (::BareRuby::aot::LAST_13 = 7, ::BareRuby::aot::LAST_13_initialized = true, ::BareRuby::aot::LAST_13);
    g_26 = ((::BareRuby::aot::K_12_initialized ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::rate_1());
    h_27 = (arg_29 = (::BareRuby::aot::LIMIT_5_initialized ? ::BareRuby::aot::LIMIT_5 : (std::terminate(), int32_t{})), arg_30 = (::BareRuby::aot::K2_14_initialized = true, ::BareRuby::aot::size_2()), ::BareRuby::aot::add_4(self_19, arg_29, arg_30));
    (::BareRuby::aot::NONE_11_initialized ? static_cast<void>(0) : std::terminate());
    i_28 = 2;
  }
}

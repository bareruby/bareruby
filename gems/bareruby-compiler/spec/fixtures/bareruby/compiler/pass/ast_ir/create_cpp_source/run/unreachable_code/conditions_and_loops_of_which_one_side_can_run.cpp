#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool NONE_4_initialized{};
bool yes_1(::BareRuby::aot::Object*, bool);
int32_t take_2(::BareRuby::aot::Object*, int32_t);
int32_t log_3(::BareRuby::aot::Object*);
bool yes_1(::BareRuby::aot::Object* self_5, bool c_6) {
  return c_6;
}
int32_t take_2(::BareRuby::aot::Object* self_7, int32_t n_8) {
  return n_8;
}
int32_t log_3(::BareRuby::aot::Object* self_9) {
  return 1;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_10{&main_object};
    bool b_11{};
    int32_t c_12{};
    bool d_13{};
    int32_t f_14{};
    int32_t g_15{};
    int32_t h_16{};
    int32_t i_17{};
    ::BareRuby::aot::NONE_4_initialized = true;
    b_11 = false;
    c_12 = 5;
    d_13 = true;
    ::BareRuby::aot::log_3(self_10);
    if (::BareRuby::aot::yes_1(self_10, false)) {
      f_14 = 4;
    } else {
      f_14 = 5;
    }
    if (::BareRuby::aot::yes_1(self_10, true)) {
      f_14 = 6;
    } else {
      ::BareRuby::aot::log_3(self_10);
      f_14 = 7;
    }
    g_15 = ::BareRuby::aot::take_2(self_10, 8);
    h_16 = ::BareRuby::aot::take_2(self_10, (::BareRuby::aot::log_3(self_10), 9));
    i_17 = ::BareRuby::aot::take_2(self_10, ::BareRuby::aot::log_3(self_10));
    if (!::BareRuby::aot::NONE_4_initialized) std::terminate();
    if (!::BareRuby::aot::NONE_4_initialized) std::terminate();
    ::BareRuby::aot::log_3(self_10);
    ::BareRuby::aot::log_3(self_10);
  }
}

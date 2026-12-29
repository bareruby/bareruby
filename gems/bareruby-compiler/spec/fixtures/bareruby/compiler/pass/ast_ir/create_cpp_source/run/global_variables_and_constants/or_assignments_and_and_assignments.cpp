#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> LIMIT_4{};
bool LIMIT_4_initialized{};
int32_t RATE_5{};
bool RATE_5_initialized{};
bool FLAG_6{};
bool FLAG_6_initialized{};
int32_t EXTRA_7{};
bool EXTRA_7_initialized{};
int32_t DEPTH_8{};
bool DEPTH_8_initialized{};
int32_t total_9{};
bool total_9_initialized{};
int32_t memo_10{};
bool memo_10_initialized{};
int32_t LIMIT_11{};
bool LIMIT_11_initialized{};
int32_t total_12{};
bool total_12_initialized{};
int32_t pass_1(::BareRuby::aot::Object*, int32_t);
void config_2(::BareRuby::aot::Object*);
int32_t memo_3();
int32_t pass_1(::BareRuby::aot::Object* self_13, int32_t n_14) {
  return n_14;
}
void config_2(::BareRuby::aot::Object* self_15) {
}
int32_t memo_3() {
  if (memo_10_initialized) {
    return memo_10;
  } else {
    memo_10 = 8;
    memo_10_initialized = true;
    return memo_10;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_16{&main_object};
    bool a_17{};
    int32_t b_18{};
    ::BareRuby::Nilable<int32_t> c_19{};
    int32_t e_20{};
    ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{};
    ::BareRuby::aot::LIMIT_4_initialized = true;
    if (!(::BareRuby::aot::LIMIT_4_initialized && ::BareRuby::aot::LIMIT_4.present)) {
      ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{true, 4};
      ::BareRuby::aot::LIMIT_4_initialized = true;
    }
    ::BareRuby::aot::RATE_5 = 2;
    ::BareRuby::aot::RATE_5_initialized = true;
    if (!::BareRuby::aot::RATE_5_initialized) std::terminate();
    ::BareRuby::aot::RATE_5 = 3;
    ::BareRuby::aot::RATE_5_initialized = true;
    ::BareRuby::aot::FLAG_6 = false;
    ::BareRuby::aot::FLAG_6_initialized = true;
    if (!::BareRuby::aot::FLAG_6_initialized) std::terminate();
    if (::BareRuby::aot::FLAG_6) {
      ::BareRuby::aot::FLAG_6 = true;
      ::BareRuby::aot::FLAG_6_initialized = true;
      a_17 = ::BareRuby::aot::FLAG_6;
    } else {
      a_17 = false;
    }
    b_18 = ::BareRuby::aot::pass_1(self_16, (::BareRuby::aot::EXTRA_7_initialized ? ::BareRuby::aot::EXTRA_7 : (::BareRuby::aot::EXTRA_7 = 5, ::BareRuby::aot::EXTRA_7_initialized = true, ::BareRuby::aot::EXTRA_7)));
    if (!::BareRuby::aot::LIMIT_4_initialized) std::terminate();
    if (::BareRuby::aot::LIMIT_4.present) {
      ::BareRuby::aot::LIMIT_4 = ::BareRuby::Nilable<int32_t>{true, 6};
      ::BareRuby::aot::LIMIT_4_initialized = true;
      c_19 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::LIMIT_4.value};
    } else {
      c_19 = ::BareRuby::Nilable<int32_t>{};
    }
    ::BareRuby::aot::config_2(self_16);
    if (!(::BareRuby::aot::DEPTH_8_initialized)) {
      ::BareRuby::aot::DEPTH_8 = 7;
      ::BareRuby::aot::DEPTH_8_initialized = true;
    }
    if (!(true)) {
      ::BareRuby::aot::config_2(self_16);
    }
    {
      if (!(::BareRuby::aot::total_9_initialized)) {
        ::BareRuby::aot::total_9 = 1;
        ::BareRuby::aot::total_9_initialized = true;
      }
    }
    {
      int32_t d_21{};
      int32_t assigned_22{};
      int32_t assigned_23{};
      if (!((::BareRuby::aot::LIMIT_11_initialized ? true : ::BareRuby::aot::LIMIT_4_initialized && ::BareRuby::aot::LIMIT_4.present))) {
        ::BareRuby::aot::LIMIT_11 = 9;
        ::BareRuby::aot::LIMIT_11_initialized = true;
      }
      if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
      if (!((::BareRuby::aot::total_12_initialized ? true : ::BareRuby::aot::total_9_initialized))) {
        assigned_22 = 10;
        if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
        if (::BareRuby::aot::total_9_initialized) {
          ::BareRuby::aot::total_9 = assigned_22;
        } else {
          ::BareRuby::aot::total_12 = assigned_22;
          ::BareRuby::aot::total_12_initialized = true;
        }
      }
      if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
      if (!::BareRuby::aot::total_12_initialized && !::BareRuby::aot::total_9_initialized) std::terminate();
      assigned_23 = 11;
      if (::BareRuby::aot::total_12_initialized && ::BareRuby::aot::total_9_initialized) std::terminate();
      if (::BareRuby::aot::total_9_initialized) {
        ::BareRuby::aot::total_9 = assigned_23;
      } else {
        ::BareRuby::aot::total_12 = assigned_23;
        ::BareRuby::aot::total_12_initialized = true;
      }
      d_21 = assigned_23;
    }
    e_20 = ::BareRuby::aot::memo_3();
  }
}

#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t total_5{};
bool total_5_initialized{};
bool last_6_initialized{};
::BareRuby::Nilable<int32_t> seen_7{};
bool seen_7_initialized{};
int32_t total_8{};
bool total_8_initialized{};
::BareRuby::Nilable<int32_t> seen_9{};
bool seen_9_initialized{};
::BareRuby::Nilable<int32_t> seen_10{};
bool seen_10_initialized{};
int32_t total_1();
int32_t reset_2();
int32_t mark_3(int32_t);
int32_t child_total_4();
int32_t total_1() {
  return (total_5_initialized ? total_5 : (std::terminate(), int32_t{}));
}
int32_t reset_2() {
  return (total_5 = 1, total_5_initialized = true, total_5);
}
int32_t mark_3(int32_t n_11) {
  return (seen_7 = ::BareRuby::Nilable<int32_t>{true, n_11}, seen_7_initialized = true, seen_7.value);
}
int32_t child_total_4() {
  return (total_8_initialized ? (total_5_initialized ? (std::terminate(), int32_t{}) : total_8) : (total_5_initialized ? total_5 : (std::terminate(), int32_t{})));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_12{&main_object};
    int32_t b_13{};
    int32_t c_14{};
    int32_t d_15{};
    {
      ::BareRuby::aot::total_5 = 0;
      ::BareRuby::aot::total_5_initialized = true;
      ::BareRuby::aot::last_6_initialized = true;
    }
    {
      int32_t a_16{};
      int32_t assigned_17{};
      int32_t assigned_18{};
      assigned_17 = 7;
      if (::BareRuby::aot::total_8_initialized && ::BareRuby::aot::total_5_initialized) std::terminate();
      if (::BareRuby::aot::total_5_initialized) {
        ::BareRuby::aot::total_5 = assigned_17;
      } else {
        ::BareRuby::aot::total_8 = assigned_17;
        ::BareRuby::aot::total_8_initialized = true;
      }
      a_16 = (assigned_18 = 8, (!(::BareRuby::aot::total_8_initialized && ::BareRuby::aot::total_5_initialized) ? static_cast<void>(0) : std::terminate()), (::BareRuby::aot::total_5_initialized ? static_cast<void>(::BareRuby::aot::total_5 = assigned_18) : static_cast<void>((::BareRuby::aot::total_8 = assigned_18, ::BareRuby::aot::total_8_initialized = true))), assigned_18);
      if (::BareRuby::aot::seen_9_initialized && ::BareRuby::aot::seen_7_initialized) std::terminate();
      if (::BareRuby::aot::seen_7_initialized) {
        ::BareRuby::aot::seen_7 = ::BareRuby::Nilable<int32_t>{};
      } else {
        ::BareRuby::aot::seen_9 = ::BareRuby::Nilable<int32_t>{};
        ::BareRuby::aot::seen_9_initialized = true;
      }
    }
    {
      int32_t assigned_19{};
      assigned_19 = 3;
      if ((::BareRuby::aot::seen_10_initialized && ::BareRuby::aot::seen_9_initialized) || (::BareRuby::aot::seen_10_initialized && ::BareRuby::aot::seen_7_initialized) || (::BareRuby::aot::seen_9_initialized && ::BareRuby::aot::seen_7_initialized)) std::terminate();
      if (::BareRuby::aot::seen_9_initialized) {
        ::BareRuby::aot::seen_9 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
      } else if (::BareRuby::aot::seen_7_initialized) {
        ::BareRuby::aot::seen_7 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
      } else {
        ::BareRuby::aot::seen_10 = ::BareRuby::Nilable<int32_t>{true, assigned_19};
        ::BareRuby::aot::seen_10_initialized = true;
      }
    }
    b_13 = ::BareRuby::aot::reset_2();
    c_14 = ::BareRuby::aot::child_total_4();
    d_15 = ::BareRuby::aot::total_1();
    ::BareRuby::aot::mark_3(4);
  }
}

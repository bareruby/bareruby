#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
void level_1(int32_t);
bool level_set_2(int32_t, int32_t);
bool level_set_3(int32_t);
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object*, bool, int32_t);
int32_t put_5(::BareRuby::aot::Object*, int32_t);
void clear_6(::BareRuby::aot::Object*);
void level_1(int32_t self_7) {
}
bool level_set_2(int32_t self_8, int32_t v_9) {
  return true;
}
bool level_set_3(int32_t self_10) {
  return false;
}
::BareRuby::Nilable<int32_t> pick_4(::BareRuby::aot::Object* self_11, bool c_12, int32_t v_13) {
  if (c_12) {
    return ::BareRuby::Nilable<int32_t>{true, v_13};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t put_5(::BareRuby::aot::Object* self_14, int32_t v_15) {
  int32_t arg_16{};
  return (arg_16 = v_15, ::BareRuby::aot::level_set_2(3, arg_16), arg_16);
}
void clear_6(::BareRuby::aot::Object* self_17) {
  return static_cast<void>(::BareRuby::aot::level_set_3(3));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_18{&main_object};
    int32_t a_19{};
    int32_t b_20{};
    int32_t c_21{};
    int32_t d_22{};
    int32_t forwarded_23{};
    int32_t arg_24{};
    int32_t arg_25{};
    a_19 = (::BareRuby::aot::level_set_2(3, 2), 2);
    b_20 = (arg_24 = ((::BareRuby::aot::pick_4(self_18, true, 1)).present ? 4 : 5), arg_25 = ((::BareRuby::aot::pick_4(self_18, true, 1)).present ? 6 : 7), ::BareRuby::aot::level_set_2(arg_24, arg_25), arg_25);
    ::BareRuby::aot::level_set_2(4, ((::BareRuby::aot::pick_4(self_18, true, 8)).present ? 9 : 10));
    ::BareRuby::aot::level_set_2(4, 11);
    c_21 = ::BareRuby::aot::put_5(self_18, 12);
    ::BareRuby::aot::clear_6(self_18);
    {
      forwarded_23 = 4;
      ::BareRuby::aot::level_1(forwarded_23);
      d_22 = (::BareRuby::aot::level_set_2(forwarded_23, 13), 13);
    }
    ::BareRuby::aot::level_set_3(4);
  }
}

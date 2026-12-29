#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t take_1(::BareRuby::aot::Object*, int32_t);
bool flag_2(::BareRuby::aot::Object*, bool);
void drop_3(::BareRuby::aot::Object*);
int32_t pick_4(::BareRuby::aot::Object*, bool);
bool deny_5(::BareRuby::aot::Object*, bool);
bool allow_6(::BareRuby::aot::Object*, bool, bool);
void skip_7(::BareRuby::aot::Object*, bool);
int32_t take_1(::BareRuby::aot::Object* self_8, int32_t n_9) {
  return n_9;
}
bool flag_2(::BareRuby::aot::Object* self_10, bool b_11) {
  return b_11;
}
void drop_3(::BareRuby::aot::Object* self_12) {
}
int32_t pick_4(::BareRuby::aot::Object* self_13, bool c_14) {
  int32_t arg_15{};
  if (c_14) {
    return 1;
  } else {
    arg_15 = 2;
  }
  return ::BareRuby::aot::take_1(self_13, arg_15);
}
bool deny_5(::BareRuby::aot::Object* self_16, bool c_17) {
  bool arg_18{};
  if (c_17) {
    return false;
  } else {
    arg_18 = false;
  }
  return ::BareRuby::aot::flag_2(self_16, arg_18);
}
bool allow_6(::BareRuby::aot::Object* self_19, bool c_20, bool d_21) {
  bool arg_22{};
  if (c_20) {
    arg_22 = true;
  } else {
    return d_21;
  }
  return ::BareRuby::aot::flag_2(self_19, arg_22);
}
void skip_7(::BareRuby::aot::Object* self_23, bool c_24) {
  if (c_24) {
    return;
  } else {
  }
  ::BareRuby::aot::drop_3(self_23);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    ::BareRuby::aot::pick_4(self_25, true);
    ::BareRuby::aot::deny_5(self_25, true);
    ::BareRuby::aot::allow_6(self_25, true, false);
    ::BareRuby::aot::skip_7(self_25, true);
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
void take_2(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> pass_3(::BareRuby::aot::Object*, bool);
int32_t test_4(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> both_5(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> nested_6(::BareRuby::aot::Object*, bool);
void alone_7(::BareRuby::aot::Object*, bool);
bool skipped_8(::BareRuby::aot::Object*, bool);
bool stopped_9(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object* self_10, ::BareRuby::Nilable<int32_t> n_11) {
  return n_11;
}
void take_2(::BareRuby::aot::Object* self_12) {
}
::BareRuby::Nilable<int32_t> pass_3(::BareRuby::aot::Object* self_13, bool c_14) {
  ::BareRuby::Nilable<int32_t> arg_15{};
  while (true) {
    if (!(c_14)) {
      arg_15 = ::BareRuby::Nilable<int32_t>{};
      break;
    }
    arg_15 = ::BareRuby::Nilable<int32_t>{true, 4};
    break;
  }
  return ::BareRuby::aot::take_1(self_13, arg_15);
}
int32_t test_4(::BareRuby::aot::Object* self_16, bool c_17) {
  uint8_t value_18{};
  while (true) {
    if (!(c_17)) {
      value_18 = 2;
      break;
    }
    value_18 = static_cast<uint8_t>(true);
    break;
  }
  if (value_18 == 1) {
    return 1;
  } else {
    return 2;
  }
}
::BareRuby::Nilable<int32_t> both_5(::BareRuby::aot::Object* self_19, bool c_20) {
  ::BareRuby::Nilable<int32_t> value_21{};
  while (true) {
    if (!(c_20)) {
      value_21 = ::BareRuby::Nilable<int32_t>{};
      break;
    }
    value_21 = ::BareRuby::Nilable<int32_t>{true, 1};
    break;
  }
  if (value_21.present) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::Nilable<int32_t> nested_6(::BareRuby::aot::Object* self_22, bool c_23) {
  ::BareRuby::Nilable<int32_t> x_24{};
  ::BareRuby::Nilable<int32_t> y_25{};
  while (true) {
    if (c_23) {
      y_25 = ::BareRuby::Nilable<int32_t>{};
      break;
    }
    y_25 = ::BareRuby::Nilable<int32_t>{true, 6};
    break;
  }
  x_24 = y_25;
  ::BareRuby::aot::take_1(self_22, x_24);
  return y_25;
}
void alone_7(::BareRuby::aot::Object* self_26, bool c_27) {
  while (!(c_27)) {
    c_27 = true;
  }
  ::BareRuby::aot::take_2(self_26);
}
bool skipped_8(::BareRuby::aot::Object* self_28, bool c_29) {
  while (c_29) {
    c_29 = false;
  }
  return c_29;
}
bool stopped_9(::BareRuby::aot::Object* self_30, bool c_31) {
  while (true) {
    if (c_31) {
      break;
    }
    c_31 = true;
  }
  return c_31;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_32{&main_object};
    ::BareRuby::aot::pass_3(self_32, true);
    ::BareRuby::aot::test_4(self_32, true);
    ::BareRuby::aot::both_5(self_32, true);
    ::BareRuby::aot::nested_6(self_32, false);
    ::BareRuby::aot::alone_7(self_32, false);
    ::BareRuby::aot::skipped_8(self_32, true);
    ::BareRuby::aot::stopped_9(self_32, false);
  }
}

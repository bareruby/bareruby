#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> value_17{};
bool value_17_initialized{};
int32_t log_1(::BareRuby::aot::Object*);
int32_t argument_2(::BareRuby::aot::Object*, int32_t);
int32_t receiver_3(::BareRuby::aot::Object*);
int32_t assigned_4(::BareRuby::aot::Object*);
int32_t expanded_5(::BareRuby::aot::Object*, int32_t);
int32_t left_6(::BareRuby::aot::Object*);
int32_t predicate_7(::BareRuby::aot::Object*);
int32_t chosen_8(::BareRuby::aot::Object*, bool);
int32_t picked_9(::BareRuby::aot::Object*, bool);
int32_t second_10(::BareRuby::aot::Object*, bool);
int32_t looped_11(::BareRuby::aot::Object*);
int32_t stopped_12(::BareRuby::aot::Object*);
int32_t omitted_13(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> returned_14(::BareRuby::aot::Object*);
int32_t get_15();
int32_t set_16();
int32_t log_1(::BareRuby::aot::Object* self_18) {
  return 1;
}
int32_t argument_2(::BareRuby::aot::Object* self_19, int32_t n_20) {
  ::BareRuby::aot::log_1(self_19);
  {
    return 2;
  }
}
int32_t receiver_3(::BareRuby::aot::Object* self_21) {
  {
    return 3;
  }
}
int32_t assigned_4(::BareRuby::aot::Object* self_22) {
  return 4;
}
int32_t expanded_5(::BareRuby::aot::Object* self_23, int32_t n_24) {
  ::BareRuby::aot::Object* self_25{};
  {
    self_25 = self_23;
    {
      return n_24;
    }
  }
}
int32_t left_6(::BareRuby::aot::Object* self_26) {
  return 5;
}
int32_t predicate_7(::BareRuby::aot::Object* self_27) {
  return 6;
}
int32_t chosen_8(::BareRuby::aot::Object* self_28, bool c_29) {
  int32_t x_30{};
  x_30 = 0;
  if (c_29) {
    x_30 = 1;
  } else {
    return 7;
  }
  return x_30;
}
int32_t picked_9(::BareRuby::aot::Object* self_31, bool c_32) {
  if (c_32) {
    return 1;
  } else {
    {
      return 8;
    }
  }
}
int32_t second_10(::BareRuby::aot::Object* self_33, bool c_34) {
  if (!(c_34)) {
    {
      return 9;
    }
  }
  return 1;
}
int32_t looped_11(::BareRuby::aot::Object* self_35) {
  while (true) {
    return 10;
  }
}
int32_t stopped_12(::BareRuby::aot::Object* self_36) {
  while (true) {
    break;
  }
  return 11;
}
int32_t omitted_13(::BareRuby::aot::Object* self_37) {
  return 12;
}
::BareRuby::Nilable<int32_t> returned_14(::BareRuby::aot::Object* self_38) {
  return ::BareRuby::Nilable<int32_t>{true, 13};
}
int32_t get_15() {
  if (value_17_initialized && value_17.present) {
    return value_17.value;
  } else {
    return 14;
  }
}
int32_t set_16() {
  return (value_17 = ::BareRuby::Nilable<int32_t>{true, 15}, value_17_initialized = true, value_17.value);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_39{&main_object};
    ::BareRuby::aot::argument_2(self_39, 1);
    ::BareRuby::aot::receiver_3(self_39);
    ::BareRuby::aot::assigned_4(self_39);
    ::BareRuby::aot::expanded_5(self_39, 1);
    ::BareRuby::aot::left_6(self_39);
    ::BareRuby::aot::predicate_7(self_39);
    ::BareRuby::aot::chosen_8(self_39, true);
    ::BareRuby::aot::picked_9(self_39, true);
    ::BareRuby::aot::second_10(self_39, true);
    ::BareRuby::aot::looped_11(self_39);
    ::BareRuby::aot::stopped_12(self_39);
    ::BareRuby::aot::omitted_13(self_39);
    ::BareRuby::aot::returned_14(self_39);
    ::BareRuby::aot::get_15();
    ::BareRuby::aot::set_16();
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t add_1(int32_t, int32_t);
int32_t log_2(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> maybe_3(::BareRuby::aot::Object*, bool);
int32_t safe_4(::BareRuby::aot::Object*, bool);
int32_t both_5(::BareRuby::aot::Object*, bool);
int32_t picked_6(::BareRuby::aot::Object*, bool);
int32_t add_1(int32_t self_7, int32_t n_8) {
  return n_8;
}
int32_t log_2(::BareRuby::aot::Object* self_9) {
  return 1;
}
::BareRuby::Nilable<int32_t> maybe_3(::BareRuby::aot::Object* self_10, bool c_11) {
  if (c_11) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t safe_4(::BareRuby::aot::Object* self_12, bool c_13) {
  ::BareRuby::Nilable<int32_t> arg_14{};
  arg_14 = ::BareRuby::aot::maybe_3(self_12, c_13);
  if (arg_14.present) {
    {
      return 2;
    }
  }
  return 3;
}
int32_t both_5(::BareRuby::aot::Object* self_15, bool c_16) {
  ::BareRuby::aot::maybe_3(self_15, c_16);
  {
    return 4;
  }
}
int32_t picked_6(::BareRuby::aot::Object* self_17, bool c_18) {
  int32_t arg_19{};
  int32_t arg_20{};
  ::BareRuby::Nilable<int32_t> arg_21{};
  arg_19 = ::BareRuby::aot::log_2(self_17);
  arg_21 = ::BareRuby::aot::maybe_3(self_17, c_18);
  if (arg_21.present) {
    {
      return 5;
    }
  }
  arg_20 = 2;
  return ::BareRuby::aot::add_1(arg_19, arg_20);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_22{&main_object};
    ::BareRuby::aot::safe_4(self_22, true);
    ::BareRuby::aot::both_5(self_22, true);
    ::BareRuby::aot::picked_6(self_22, true);
  }
}

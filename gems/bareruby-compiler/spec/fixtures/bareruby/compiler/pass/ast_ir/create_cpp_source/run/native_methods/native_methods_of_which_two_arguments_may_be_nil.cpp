#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> number_1(::BareRuby::aot::Object*, bool);
uint8_t flag_2(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> number_1(::BareRuby::aot::Object* self_3, bool c_4) {
  if (c_4) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
uint8_t flag_2(::BareRuby::aot::Object* self_5, bool c_6) {
  if (c_6) {
    return static_cast<uint8_t>(false);
  } else {
    return 2;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_7{&main_object};
    ::BareRuby::Nilable<int32_t> arg_8{};
    uint8_t arg_9{};
    ::BareRuby::Nilable<int32_t> arg_10{};
    uint8_t arg_11{};
    ::BareRuby::Nilable<int32_t> arg_12{};
    uint8_t arg_13{};
    ::BareRuby::Object::show((arg_8 = ::BareRuby::aot::number_1(self_7, true), arg_9 = ::BareRuby::aot::flag_2(self_7, true), (arg_8.present || arg_9 != 2 ? (arg_9 != 2 ? (arg_8.present ? ::BareRuby::Object::int_int(arg_8.value, arg_9 == 1) : ::BareRuby::Object::nil_int(arg_9 == 1)) : (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
    ::BareRuby::Object::show((arg_10 = ::BareRuby::aot::number_1(self_7, false), arg_11 = ::BareRuby::aot::flag_2(self_7, true), (arg_10.present || arg_11 != 2 ? (arg_11 != 2 ? (arg_10.present ? ::BareRuby::Object::int_int(arg_10.value, arg_11 == 1) : ::BareRuby::Object::nil_int(arg_11 == 1)) : (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
    ::BareRuby::Object::show((arg_12 = ::BareRuby::aot::number_1(self_7, false), arg_13 = ::BareRuby::aot::flag_2(self_7, false), (arg_12.present || arg_13 != 2 ? (arg_13 != 2 ? (arg_12.present ? ::BareRuby::Object::int_int(arg_12.value, arg_13 == 1) : ::BareRuby::Object::nil_int(arg_13 == 1)) : (std::terminate(), int32_t{})) : ::BareRuby::Object::nil_nil())));
  }
}

#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_2, bool c_3) {
  if (c_3) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    ::BareRuby::Nilable<int32_t> x_5{};
    ::BareRuby::Nilable<int32_t> y_6{};
    ::BareRuby::Nilable<int32_t> arg_7{};
    ::BareRuby::Nilable<int32_t> arg_8{};
    ::BareRuby::Nilable<int32_t> arg_9{};
    ::BareRuby::Nilable<int32_t> arg_10{};
    ::BareRuby::Nilable<int32_t> arg_11{};
    x_5 = ::BareRuby::aot::maybe_1(self_4, true);
    ::BareRuby::Object::show((arg_7 = ::BareRuby::aot::maybe_1(self_4, true), (x_5.present ? (arg_7.present ? ::BareRuby::Integer::eq_int(x_5.value, arg_7.value) : ::BareRuby::Integer::eq_nil(x_5.value)) : ::BareRuby::NilClass::eq_int(arg_7.value))));
    ::BareRuby::Object::show((arg_8 = ::BareRuby::aot::maybe_1(self_4, false), (x_5.present ? (arg_8.present ? ::BareRuby::Integer::eq_int(x_5.value, arg_8.value) : ::BareRuby::Integer::eq_nil(x_5.value)) : ::BareRuby::NilClass::eq_int(arg_8.value))));
    ::BareRuby::Object::show((arg_9 = ::BareRuby::aot::maybe_1(self_4, false), (arg_9.present ? (x_5.present ? ::BareRuby::Integer::eq_int(arg_9.value, x_5.value) : ::BareRuby::Integer::eq_nil(arg_9.value)) : ::BareRuby::NilClass::eq_int(x_5.value))));
    if (x_5.present) {
      (arg_10 = ::BareRuby::aot::maybe_1(self_4, true), (arg_10.present ? static_cast<uint8_t>(::BareRuby::Integer::eq_int(x_5.value, arg_10.value)) : static_cast<uint8_t>(::BareRuby::Integer::eq_nil(x_5.value))));
    }
    y_6 = (arg_11 = ::BareRuby::aot::maybe_1(self_4, false), (arg_11.present ? static_cast<void>(::BareRuby::Object::level(arg_11.value)) : static_cast<void>(::BareRuby::Object::level_nil())), arg_11);
    (x_5.present ? static_cast<void>(::BareRuby::Object::level(x_5.value)) : static_cast<void>(::BareRuby::Object::level_nil()));
  }
}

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
    ::BareRuby::Nilable<int32_t> arg_12{};
    ::BareRuby::Nilable<int32_t> arg_13{};
    ::BareRuby::Nilable<int32_t> arg_14{};
    ::BareRuby::Nilable<int32_t> arg_15{};
    ::BareRuby::Nilable<int32_t> arg_16{};
    x_5 = ::BareRuby::aot::maybe_1(self_4, true);
    ::BareRuby::Object::show((arg_7 = x_5, arg_8 = ::BareRuby::aot::maybe_1(self_4, true), (arg_7.present ? (arg_8.present ? ::BareRuby::Integer::eq_int(arg_7.value, arg_8.value) : ::BareRuby::Integer::eq_nil(arg_7.value)) : ::BareRuby::NilClass::eq_int(arg_8.value))));
    ::BareRuby::Object::show((arg_9 = x_5, arg_10 = ::BareRuby::aot::maybe_1(self_4, false), (arg_9.present ? (arg_10.present ? ::BareRuby::Integer::eq_int(arg_9.value, arg_10.value) : ::BareRuby::Integer::eq_nil(arg_9.value)) : ::BareRuby::NilClass::eq_int(arg_10.value))));
    ::BareRuby::Object::show((arg_11 = ::BareRuby::aot::maybe_1(self_4, false), arg_12 = x_5, (arg_11.present ? (arg_12.present ? ::BareRuby::Integer::eq_int(arg_11.value, arg_12.value) : ::BareRuby::Integer::eq_nil(arg_11.value)) : ::BareRuby::NilClass::eq_int(arg_12.value))));
    arg_13 = x_5;
    if (arg_13.present) {
      (arg_14 = ::BareRuby::aot::maybe_1(self_4, true), (arg_14.present ? static_cast<uint8_t>(::BareRuby::Integer::eq_int(arg_13.value, arg_14.value)) : static_cast<uint8_t>(::BareRuby::Integer::eq_nil(arg_13.value))));
    }
    y_6 = (arg_15 = ::BareRuby::aot::maybe_1(self_4, false), (arg_15.present ? static_cast<void>(::BareRuby::Object::level(arg_15.value)) : static_cast<void>(::BareRuby::Object::level_nil())), arg_15);
    (arg_16 = x_5, (arg_16.present ? static_cast<void>(::BareRuby::Object::level(arg_16.value)) : static_cast<void>(::BareRuby::Object::level_nil())));
  }
}

#include <cstdint>
#include <exception>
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
    ::BareRuby::Nilable<int32_t> arg_6{};
    ::BareRuby::Nilable<int32_t> arg_7{};
    ::BareRuby::Nilable<int32_t> arg_8{};
    ::BareRuby::Nilable<int32_t> arg_9{};
    ::BareRuby::Nilable<int32_t> arg_10{};
    ::BareRuby::Nilable<int32_t> arg_11{};
    ::BareRuby::Nilable<int32_t> arg_12{};
    x_5 = ::BareRuby::aot::maybe_1(self_4, true);
    ::BareRuby::Object::show((arg_6 = x_5, (arg_6.present ? ::BareRuby::Integer::eq_int(3, arg_6.value) : ::BareRuby::Integer::eq_nil(3))));
    ::BareRuby::Object::show((arg_7 = ::BareRuby::aot::maybe_1(self_4, false), (arg_7.present ? ::BareRuby::Integer::eq_int(3, arg_7.value) : ::BareRuby::Integer::eq_nil(3))));
    (arg_9 = (arg_8 = x_5, (arg_8.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::cmp_int(3, arg_8.value)} : (::BareRuby::Integer::cmp_nil(3), ::BareRuby::Nilable<int32_t>{}))), (arg_9.present ? static_cast<void>(::BareRuby::Object::show_int(arg_9.value)) : static_cast<void>(::BareRuby::Object::show_nil())));
    (arg_11 = (arg_10 = ::BareRuby::aot::maybe_1(self_4, false), (arg_10.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::Integer::cmp_int(3, arg_10.value)} : (::BareRuby::Integer::cmp_nil(3), ::BareRuby::Nilable<int32_t>{}))), (arg_11.present ? static_cast<void>(::BareRuby::Object::show_int(arg_11.value)) : static_cast<void>(::BareRuby::Object::show_nil())));
    ::BareRuby::Object::show_int((arg_12 = x_5, (arg_12.present ? ::BareRuby::Integer::plus_int(3, arg_12.value) : (std::terminate(), int32_t{}))));
  }
}

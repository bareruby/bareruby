#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_2, bool c_3) {
  if (c_3) {
    return ::BareRuby::Nilable<int32_t>{true, 5};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    int64_t a_5{};
    int64_t b_6{};
    ::BareRuby::Nilable<int64_t> c_7{};
    uint8_t d_8{};
    uint32_t e_9{};
    int64_t arg_10{};
    int64_t arg_11{};
    ::BareRuby::Nilable<int32_t> arg_12{};
    uint32_t arg_13{};
    uint32_t arg_14{};
    a_5 = ::BareRuby::Integer::add(static_cast<int64_t>(1), static_cast<int64_t>(2));
    b_6 = (arg_10 = static_cast<int64_t>(::BareRuby::Integer::one()), arg_11 = static_cast<int64_t>(::BareRuby::Integer::one()), ::BareRuby::Integer::add(arg_10, arg_11));
    arg_12 = ::BareRuby::aot::maybe_1(self_4, true);
    if (arg_12.present) {
      c_7 = ::BareRuby::Nilable<int64_t>{true, ::BareRuby::Integer::add(static_cast<int64_t>(arg_12.value), static_cast<int64_t>(3))};
    } else {
      c_7 = ::BareRuby::Nilable<int64_t>{};
    }
    d_8 = ::BareRuby::Integer::low(1);
    e_9 = (arg_13 = static_cast<uint32_t>(d_8), arg_14 = static_cast<uint32_t>(d_8), ::BareRuby::Integer::mask(arg_13, arg_14));
  }
}

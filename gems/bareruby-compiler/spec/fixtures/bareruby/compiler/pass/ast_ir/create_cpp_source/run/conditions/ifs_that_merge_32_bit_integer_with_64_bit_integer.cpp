#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int64_t> take_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int64_t>);
::BareRuby::Nilable<int32_t> maybe_1(::BareRuby::aot::Object* self_3, bool c_4) {
  if (c_4) {
    return ::BareRuby::Nilable<int32_t>{true, 1};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::Nilable<int64_t> take_2(::BareRuby::aot::Object* self_5, ::BareRuby::Nilable<int64_t> n_6) {
  return n_6;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_7{&main_object};
    bool t_8{};
    ::BareRuby::Nilable<int64_t> l_9{};
    ::BareRuby::Nilable<int64_t> k_10{};
    t_8 = true;
    if (t_8) {
      l_9 = static_cast<::BareRuby::Nilable<int64_t>>(::BareRuby::aot::maybe_1(self_7, t_8));
    } else {
      l_9 = ::BareRuby::Nilable<int64_t>{true, 3000000000};
    }
    k_10 = ::BareRuby::aot::take_2(self_7, (t_8 ? static_cast<::BareRuby::Nilable<int64_t>>(::BareRuby::aot::maybe_1(self_7, t_8)) : ::BareRuby::Nilable<int64_t>{true, 3000000000}));
  }
}

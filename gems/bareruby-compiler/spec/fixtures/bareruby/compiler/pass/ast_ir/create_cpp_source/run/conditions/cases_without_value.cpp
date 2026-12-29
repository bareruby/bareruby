#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> take_2(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
bool flag_1(::BareRuby::aot::Object* self_3) {
  return true;
}
::BareRuby::Nilable<int32_t> take_2(::BareRuby::aot::Object* self_4, ::BareRuby::Nilable<int32_t> n_5) {
  return n_5;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_6{&main_object};
    bool t_7{};
    ::BareRuby::Nilable<int32_t> w_8{};
    ::BareRuby::Nilable<int32_t> v_9{};
    t_7 = true;
    if (t_7 || ::BareRuby::aot::flag_1(self_6)) {
      w_8 = ::BareRuby::Nilable<int32_t>{true, 1};
    } else if (::BareRuby::aot::flag_1(self_6)) {
      w_8 = ::BareRuby::Nilable<int32_t>{};
    } else {
      w_8 = ::BareRuby::Nilable<int32_t>{};
    }
    if (t_7) {
      w_8 = ::BareRuby::Nilable<int32_t>{true, 2};
    } else {
      w_8 = ::BareRuby::Nilable<int32_t>{true, 3};
    }
    v_9 = ::BareRuby::aot::take_2(self_6, (t_7 ? ::BareRuby::Nilable<int32_t>{true, 4} : (::BareRuby::aot::flag_1(self_6) ? ::BareRuby::Nilable<int32_t>{true, 5} : ::BareRuby::Nilable<int32_t>{})));
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>);
int32_t check_2(::BareRuby::aot::Object*, bool);
void none_3(::BareRuby::aot::Object*);
void drop_4(::BareRuby::aot::Object*);
::BareRuby::Nilable<int32_t> take_1(::BareRuby::aot::Object* self_5, ::BareRuby::Nilable<int32_t> n_6) {
  return n_6;
}
int32_t check_2(::BareRuby::aot::Object* self_7, bool c_8) {
  if (c_8) {
    return 1;
  } else {
    return 2;
  }
}
void none_3(::BareRuby::aot::Object* self_9) {
}
void drop_4(::BareRuby::aot::Object* self_10) {
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    bool t_12{};
    ::BareRuby::Nilable<int32_t> a_13{};
    ::BareRuby::Nilable<int32_t> b_14{};
    ::BareRuby::Nilable<int32_t> c_15{};
    ::BareRuby::Nilable<int32_t> d_16{};
    t_12 = true;
    a_13 = ::BareRuby::aot::take_1(self_11, (t_12 ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::check_2(self_11, t_12)} : ::BareRuby::Nilable<int32_t>{}));
    b_14 = (c_15 = (t_12 ? ::BareRuby::Nilable<int32_t>{true, 1} : ::BareRuby::Nilable<int32_t>{}));
    d_16 = ::BareRuby::aot::take_1(self_11, (t_12 ? (::BareRuby::aot::none_3(self_11), ::BareRuby::Nilable<int32_t>{true, 2}) : ::BareRuby::Nilable<int32_t>{}));
    ((t_12 ? static_cast<void>(::BareRuby::aot::none_3(self_11)) : static_cast<void>(0)), ::BareRuby::aot::drop_4(self_11));
  }
}

#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t id_1(::BareRuby::aot::Object*, int32_t);
int32_t label_2(::BareRuby::aot::Object*, int32_t);
int32_t back_3(::BareRuby::aot::Object*, bool);
int32_t id_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
  return n_5;
}
int32_t label_2(::BareRuby::aot::Object* self_6, int32_t key_7) {
  return key_7;
}
int32_t back_3(::BareRuby::aot::Object* self_8, bool c_9) {
  int32_t arg_10{};
  if (c_9) {
    return 2;
  } else {
    arg_10 = 3;
  }
  return ::BareRuby::aot::label_2(self_8, arg_10);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    int32_t arg_12{};
    (::BareRuby::aot::id_1(self_11, 4), arg_12 = ::BareRuby::aot::id_1(self_11, 5), ::BareRuby::aot::label_2(self_11, arg_12));
    (::BareRuby::aot::id_1(self_11, 6), ::BareRuby::aot::label_2(self_11, 7));
    ::BareRuby::aot::label_2(self_11, ::BareRuby::aot::id_1(self_11, 9));
    ::BareRuby::aot::back_3(self_11, true);
  }
}

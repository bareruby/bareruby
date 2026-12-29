#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::aot::Object* me_1(::BareRuby::aot::Object*);
::BareRuby::aot::Object* call_me_2(::BareRuby::aot::Object*);
::BareRuby::aot::Object* me_1(::BareRuby::aot::Object* self_3) {
  return self_3;
}
::BareRuby::aot::Object* call_me_2(::BareRuby::aot::Object* self_4) {
  return ::BareRuby::aot::me_1(self_4);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_5{&main_object};
    ::BareRuby::aot::Object* y_6{};
    ::BareRuby::aot::Object* z_7{};
    y_6 = ::BareRuby::aot::me_1(self_5);
    z_7 = ::BareRuby::aot::call_me_2(self_5);
  }
}

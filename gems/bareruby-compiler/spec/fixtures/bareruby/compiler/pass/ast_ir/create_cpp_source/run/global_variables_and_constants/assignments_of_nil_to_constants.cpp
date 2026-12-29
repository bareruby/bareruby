#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool Foo_4{true};
bool Bar_5{true};
bool Foo_3_initialized{};
bool foo_1();
bool foo_2(::BareRuby::aot::Object*);
bool foo_1() {
  return (Foo_3_initialized ? false : Foo_4);
}
bool foo_2(::BareRuby::aot::Object* self_6) {
  return Foo_4;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_7{&main_object};
    bool b_8{};
    bool c_9{};
    int32_t d_10{};
    bool e_11{};
    int32_t f_12{};
    {
      bool a_13{};
      a_13 = ::BareRuby::aot::foo_1();
      ::BareRuby::aot::Foo_3_initialized = true;
    }
    b_8 = ::BareRuby::aot::foo_2(self_7);
    ::BareRuby::aot::Foo_4 = false;
    c_9 = ::BareRuby::aot::foo_2(self_7);
    if (::BareRuby::aot::Foo_4) {
      d_10 = 1;
    } else {
      d_10 = 2;
    }
    if (!(::BareRuby::aot::Foo_4)) {
      ::BareRuby::aot::Foo_4 = b_8;
    }
    if (::BareRuby::aot::Foo_4) {
      ::BareRuby::aot::Foo_4 = false;
    }
    e_11 = (::BareRuby::aot::Foo_4 = b_8, ::BareRuby::aot::Foo_4);
    ::BareRuby::aot::Bar_5 = false;
    if (::BareRuby::aot::Bar_5) {
      f_12 = 1;
    } else {
      f_12 = 2;
    }
  }
}

#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t returned_1(::BareRuby::aot::Object*, bool);
int32_t returned_1(::BareRuby::aot::Object* self_2, bool a_3) {
  int32_t x_4{};
  int32_t value_5{};
  x_4 = 1;
  {
    {
      {
        {
          if (a_3) {
            value_5 = x_4;
            goto leave_6;
          }
          ::BareRuby::Object::show(2);
        }
        {
          x_4 = 3;
          ::BareRuby::Object::show(x_4);
        }
        goto end_1;
        leave_6: {
          x_4 = 3;
          ::BareRuby::Object::show(x_4);
          goto leave_7;
        }
        end_1:;
      }
      ::BareRuby::Object::show(4);
    }
    {
      ::BareRuby::Object::show(5);
    }
    goto end_2;
    leave_7: {
      ::BareRuby::Object::show(5);
      return value_5;
    }
    end_2:;
  }
  return x_4;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_8{&main_object};
    ::BareRuby::Object::show(::BareRuby::aot::returned_1(self_8, true));
    ::BareRuby::Object::show(::BareRuby::aot::returned_1(self_8, false));
  }
}

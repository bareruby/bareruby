#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_1{&main_object};
    int32_t x_2{};
    x_2 = 1;
    {
      int32_t a_3{};
      a_3 = 2;
      {
        float a_4{};
        a_4 = 2.5f;
      }
      a_3 = 3;
      {
        bool b_5{};
        b_5 = true;
      }
    }
    x_2 = 4;
    {
      int32_t a_6{};
      a_6 = 5;
    }
  }
}
